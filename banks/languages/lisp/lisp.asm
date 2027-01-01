; Lisp for VMH11. ROM bank 4.
;
; docs/lisp.md is the manual, and says how this works inside. In short, there are four parts:
;
;   1. THE EVALUATOR, from EVAL on, works an expression out. It is machine code, and is what runs nearly all the time.
;   2. THE LIST MACHINE. What runs seldom, reading and printing for the most part, is not machine code. It is written in the
;      instructions of a small machine made for lists: CAR, CONS, PUSH, IFNIL and so on. Its inner loop is as B8Script's is:
;      it reads a byte and jumps to that byte's handler, which is a few lines of machine code.
;   3. THE CORE is what is written in those instructions, in lisp-core.asm. ROM cannot be read as data, so power-on stores it
;      in RAM.
;   4. THE LIBRARY. What Lisp can say for itself, it does: PRELUDE.LSP is Lisp, and power-on reads it as if it were
;      typed.
;
; ---- What a value is
;   A value is 16 bits: the address of four bytes. It always divides by 4. The first of the four says what is there:
;
;       bit 1 off       a cons:     first half (2 bytes), second half (2)
;       2               a number:   2, a place, its 16 bits
;       6               a closure:  6, a place, the address of its inside: the list (parameters variables . body)
;       10              a macro:    10, a place, the same
;       14 and more     a symbol:   its kind, a place, its value (2 bytes)
;
;   A cons's first byte is the low byte of a value, which divides by 4. So bit 1 tells a cons from all the rest. Bit 0
;   says that the cell is free. (The collector uses it as its mark, and bit 0 of the third byte for the way back: see GC.)
;   "A place" is a byte that DISP can jump by. When the thing is the first in a form, that is where the evaluator goes: to the
;   code of a built-in name, to CLOS for a closure, to MAC for a macro, and to an error for anything that cannot be called.
;   A symbol's kind has more bits:
;       $10, $20, $30   its code is a function of one argument, of two, or of none. Without either bit it is a special
;                       form, which works its own arguments out, or a name that has no code
;       $40             the person gave it its value: save will write it (see OWN)
;       $80             it has been a parameter, so a frame may have a value for it (see ATOM)
;
;       $00FC - $0FFB   the symbols. The first is nil. It is the only value whose high byte is 0, so to ask for nil is
;                       to look at one byte
;       $3000 - $BFFF   the cells
;       $FF00, $FF04    no values: a mark on the stack, and what a symbol without a value has for one
;
;   A symbol's name is not in its cell. The names stand in a row from $1000, each as its length and its characters, in the
;   order of the symbols: see NAMEOF. A string is a symbol whose name starts with a quote mark
;   and whose value is itself.
;
; ---- Three things of the real machine are used all through this file:
;   LDA X+, LMP       X is a register pair, low half first: MAR = the address in it. LDA X+ leaves MAR on the high half, and
;                     LMP takes that and A. LDA M+, LMP does the same with a pointer that MAR is on: so a chain of
;                     pointers is followed without putting any of them away. LMPA is LMP and LDA M+ in one instruction, a byte and
;                     a step less than the two, and LMPD is LMP and DISP.
;   Storing through a pointer. A has to hold the byte, so it cannot also bring the address to MAR. The low half comes from
;                     its register. The high half is first left in the page SCR, at the pointer's low byte, where LMH M+
;                     fetches it: LML X,#>SCR and LMH M+. SCR is used for nothing else.
;   LML OA            MAR = the cell whose number the cell OA holds: how the list machine finds its registers.

; ---- page $FE: the cells ----
; The 16 registers of the machine. Mostly they are used in pairs, and a pair is named by its first.
V       = $00           ; a value: every routine leaves its answer here
E       = $02           ; the expression being worked out
X       = $04           ; what is left of a list: a form's arguments, a function's body
ENV     = $06           ; the variables that E is worked out among
SPL     = $08           ; the first free byte of the long stack, which grows up
SPH     = $09
FREE    = $0A           ; the cell that will be handed out next, if it is a free one: see NEWCELL
T       = $0C           ; the first argument of a function of two (the other is in V), and work
N       = $0E           ; two bytes to hand. In N ATOM is told what kind of thing E is
M       = $0F
; The rest of the list machine's registers. An instruction names a register by its first cell's number.
F       = $10           ; a call whose arguments are being worked out: see ARGS
Y       = $12           ;   and where the next of them goes. Work for the core
Z       = $14           ; work
W       = $16
KNIL    = $18           ; seven registers that never change: nil,
KT      = $1A           ;   t,
KMARK   = $1C           ;   the mark that the core puts on the stack under a row of values,
KQUOTE  = $1E           ;   and the symbols quote,
KDOT    = $20           ;   the dot,
KDEFINE = $22           ;   define
KMACRO  = $24           ;   and macro
IPL     = $26           ; IP: the instruction of the core that is being done
IPH     = $27
SRC     = $28           ; where the next character to read is
SYMEND  = $2A           ; where the next new symbol's cell will be
Q       = $2C           ; a pointer that walks: the frames, a name
CNT     = $2E           ; a count
SGN     = $2F           ; signs, for dividing
SQ      = $30
OA      = $31           ; the two registers that LOAD, STORE and MOVE work on,
OB      = $32           ;   by their numbers
OFF     = $33           ; and which half: 0 or 2
D       = $34           ; scratch: a place in a buffer, a byte to keep
CH      = $35           ; the character that was read, or what kind of thing TYPE found
FLAG    = $36           ; the answer of the last test: 0 is yes
MODE    = $37           ; where the text comes from: 0 the keyboard, 1 a file, 2 the ROM's own library
DEPTH   = $38           ; how many brackets are open
QF      = $39           ; printing: 1 shows a string with its quotes
QM      = $3A           ; a quote mark was seen
KHEAD   = $3B           ; the keys that have come and not been used are in KBUF,
KTAIL   = $3C           ;   from KHEAD up to KTAIL. Both wrap round at 256
COL     = $3D           ; characters sent since the last CR
OUTM    = $3E           ; where EMIT sends: 0 the screen, 1 a file on the card, 2 nowhere: it only counts
IND     = $3F           ; the pretty printer: how far in a new line starts
EMSG    = $40           ; an error: which message
CHO     = $41           ; the character EMIT sends
BP      = $42           ; PNUM: where the last digit went
DIGITS  = $43           ; $43 to $47: the digits of a number being printed
BUFEND  = $48
OUTS    = $48           ; the pretty printer: where EMIT was sending before it began to count,
MCNT    = $49           ;   and the count: 255 is "that or more"
RN      = $4A           ; random's number (two cells)
OUTP    = $4C           ; save: where in SDBUF the next character goes (two cells)
LN      = $4E           ; save: the file's length (two cells)
PROMPT  = $50           ; not 0 while the prompt itself is reading: a program that reads shows no >
MP      = $51           ; PSTR: the page its message is in,
MS      = $52           ;   and where in it the next character is
LI      = $53           ; RDLINE: how many characters the line has so far
H       = $54           ; the place of the function whose arguments are being worked out: a byte for DISP
HP      = $55           ; the short stack: the first free cell of it. See WAIT
WP      = $56           ; SPILL walks along it with this
SCANEND = $57           ; the page where the search for a free cell ends: see FINDCELL
GONE    = $58           ; FINDCELL: not 0 when it has collected already
STEP    = $59           ; the collector: how far apart the things in a range are
HV      = $5A           ; SYMBOL: the sum of the name's characters,
BANK    = $5B           ;   and which of the four symbols that NAMELO has one address for
NAMEND  = $5C           ; where the next name will be (two cells)
KEPT    = $5E           ; the collector keeps V, E, X, ENV, T, N and M here, while it uses their cells itself ($5E to $69)
; The collector's own names for the registers, while it runs
C       = V             ; the cell it is at,
P       = E             ;   and the one it came from
RA      = X             ; a range of memory that holds values: from here
RZ      = ENV           ;   up to here
; The short stack: a cell for each thing that waits for a value. See WAIT.
WAIT0   = $70           ; the first always holds @BACK0
WAIT1   = $71           ; ($71 to $7F: when HP comes to $80 it is full)
; The card's cells: sd.asm says what each is.
SDS     = $80
SDB     = $81
SDSEL   = $82
SDP     = $83
SDTO    = $84
SDIDLE  = $86
SDN     = $87
SDW     = $89
SDT     = $8A
SDNB    = $8B
SDQ     = $8C
SDJ     = $8D
SLOT    = $8E
DOFF    = $8F
DSEC    = $90
C0      = $91           ; a command to the card: its first byte, four of argument (C3 and C4 are the
C1      = $92           ;   low half of a sector's number: the file, and which of its sectors), and
C2      = $93           ;   its checksum
C3      = $94
C4      = $95
C5      = $96
SDY     = $97           ; where a sector's next byte comes from or goes to (two cells)
SDPRE   = C0-40
SDFLD   = $9A           ; the folder of the card that sd.asm looks in: TXT at the start, and then LSP (see start.asm)
STN     = CNT           ; start.asm: the key,
STP     = N             ;   and a pointer into its text (two cells)
        RETURNS $A0,$DF ; the ways back from this file's routines and the card's: the assembler gives them out
RBR     = $F8           ; UART: character in, or out. With the speed switch on: the divisor,
DLM     = $F9           ;   low half here and high half here
FCR     = $FA           ; its 16-character buffers
LCR     = $FB           ; bit 7 is the speed switch
MCR     = $FC           ; bit 5: it works RTS and CTS by itself. Bit 1: RTS
LSR     = $FD           ; bit 0 = a character is waiting, bit 5 = ready to send
MSR     = $FE           ; bit 7 = the card's data line, upside down

; ---- the rest of RAM ----
NIL     = $00FC         ; nil is the first symbol
SYMS    = $00FC         ; the symbols: 960 of 4 bytes
S_T     = $0100         ;   (the first six are nil, t, quote, the dot, define and macro: the table at
N_QUOTE = $0104         ;   BOOTTAB starts with them)
N_DOT   = $0108
N_DEFINE = $010C
N_MACRO = $0110
SYMLAST = $0FFC         ;   and here there is no room for one more
NAMES   = $1000         ; their names: a length and its characters, each. 6K, less a page that stays free
CORE    = $2800         ; the core: three pages
SMALL   = $2B00         ; the numbers 0 to 63, ready-made: see RETNUM
NAMELO  = $2C00         ; where the names are: for every fourth symbol the address of its name, low half here
NAMEHI  = $2D00         ;   and high half here. See NAMEOF
BACKS   = $2E00         ; coming back from the long stack: see WAIT
SAVES   = $2F00         ;   and going onto it
HEAP    = $3000         ; the cells: 9,216 of 4 bytes. The last page of them, 64, is the prompt's: see FINDCELL
        IF STRESS
HEAPEND = $5000         ; (The build for testing collects before every single cell. It has 2,048
HEAPN   = $20           ;   cells, so that each collection is short.)
        ELSE
HEAPEND = $C000
HEAPN   = $90           ;   (their pages: $30 to $BF)
        ENDIF
STACK   = $C000         ; the long stack, 12.25K: values, marks, and where to come back to. See PUSHR
STKEND  = $F100
HEADS   = $F100         ; to find a symbol by its name: see SYMBOL
LINKS   = $F200         ;   (four pages)
ERRS    = $F600         ; the messages that say what went wrong
TBUF    = $F700         ; a name being read: its length, and its characters. And a file's name
SDNAME  = TBUF          ;   (from its second byte: see NAMEIN)
SCR     = $F800         ; scratch, for storing through a pointer: see the top
SDBUF   = $F900         ; the card: a sector, two pages long. Its two bytes of checksum run on
SDEND   = $FB00         ;   into the first two bytes of the messages' page, which are not used
MSGS    = $FB00         ; the other messages
LBUF    = $FC00         ; the line that was typed, with a CR and a 0 after it
KBUF    = $FD00         ; keys that have come and not been used
MARKV   = $FF00         ; the mark. No value is in page $FF
UNBOUND = $FF04         ; what a symbol without a value has for one. It looks like a name whose code is the error
BOOTTAB = $D000         ; At power-on only, in what will be the stack: the ROM's own names,
PRELUDE = $D400         ;   and its library
WIDTH   = 78            ; the pretty printer: what fits on a line

; ---- what the first byte of a value is: see the top ----
NUMBER_ = 2
CLOSURE = 6
MACRO_  = 10
SYMBOL_ = 14            ; a symbol with no code, or whose code is a special form
FUN1    = $1E           ; one whose code is a function of one argument,
FUN2    = $2E           ;   of two,
FUN0    = $3E           ;   or of none
WITHXE  = 1             ; what SPILL saves with something that waits: X and ENV,
WITHALL = 2             ;   X, ENV, F and Y,
WITHX   = 3             ;   X,
WITHFY  = 4             ;   F and Y,
WITHF   = 5             ;   or F
OWNED   = $40           ; and the two marks that a symbol can have as well
LOCAL_  = $80

; ============================================================
;  Macros for the machine code
; ============================================================
; ---- reading through a pointer. r, s and d are pairs. s has to be one of the machine's registers
        MACRO COPY              ; COPY d,s: d = s
        LDA \2
        STA \1
        LDA \2+1
        STA \1+1
        ENDM
        MACRO NILTO             ; NILTO d: d = nil
        LDM \1
        STI #<NIL
        STI #>NIL
        ENDM
        MACRO FIRST             ; FIRST s: A = the first byte of what s points at: what kind of thing it is
        LDA \1+
        LMPA
        ENDM
        MACRO BYTE              ; BYTE s,n: A = byte n of it. (A value divides by 4, so this never carries)
        LDA \1+
        ADD #\2
        LMPA
        ENDM
        MACRO HALF1             ; HALF1 d,s: d = the first half of the cons s. d and s are not the same
        FIRST \2
        STA \1
        BYTE \2,1
        STA \1+1
        ENDM
        MACRO HALF2             ; HALF2 d,s: d = the second half
        BYTE \2,2
        STA \1
        BYTE \2,3
        STA \1+1
        ENDM
        MACRO HEAD1             ; HEAD1 s: s = its own first half
        FIRST \1
        STA M
        BYTE \1,1
        STA \1+1
        LDA M
        STA \1
        ENDM
        MACRO REST              ; REST s: s = its own second half
        BYTE \1,2
        STA M
        BYTE \1,3
        STA \1+1
        LDA M
        STA \1
        ENDM
        MACRO AIM               ; AIM s: MAR = the address in the pair s, wherever in page $FE that is
        LDA \1
        INM
        LMP
        ENDM
        MACRO EACHX             ; EACHX a: E = the first thing of the list X, and X = the rest. If X is no cons, go to a
        FIRST X
        STA E
        AND #2
        JNZ \1
        INC X                   ; (X steps through its cell. It ends as the second half, so nobody sees it on the way)
        LMPA
        STA E+1
        INC X
        LMPA
        STA M
        INC X
        LMPA
        STA X+1
        LDA M
        STA X
        ENDM
        MACRO EACHOF            ; EACHOF a,b: E = the first thing of the list X. If nothing comes after it go to b, or else X = the
        FIRST X                 ;   rest. If X is no cons, go to a
        STA E
        AND #2
        JNZ \1
        BYTE X,1
        STA E+1
        BYTE X,3
        JZ  \2
        STA M
        BYTE X,2
        STA X
        LDA M
        STA X+1
        ENDM
        MACRO KINDE             ; KINDE a: N = what kind of thing E is, as ATOM wants it. If it is a cons, go to a
        FIRST E
        STA N
        AND #2
        JZ  \1
        ENDM
; ---- the long stack. Room is made for all that will be put there, and then each byte goes where SP points.
;      Making room is to write the stack's page into SCR, at the low bytes where the new ones will stand: see the top.
;      What is put there together stays in one page: if it does not fit into this one it goes into the next, and
;      so what is taken off together needs no thought of pages. ROOMn a: for n bytes. If they do not fit, go to a, which is
;      CALL NEWPAGE and back to before the ROOMn.
        MACRO ROOM2
        LDA SPL
        ADD #2
        JC  \1
        LDA SPH
        LML SPL,#>SCR
        STA M+
        STA M+
        ENDM
        MACRO ROOM4
        LDA SPL
        ADD #4
        JC  \1
        LDA SPH
        LML SPL,#>SCR
        STA M+
        STA M+
        STA M+
        STA M+
        ENDM
        MACRO ROOM6
        LDA SPL
        ADD #6
        JC  \1
        LDA SPH
        LML SPL,#>SCR
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        ENDM
        MACRO ROOM10
        LDA SPL
        ADD #10
        JC  \1
        LDA SPH
        LML SPL,#>SCR
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        ENDM
        MACRO ONTOA             ; ONTOA: the byte A goes on the stack
        LML SPL,#>SCR
        LMH M+
        STA M+
        INC SPL
        ENDM
        MACRO ONTO              ; ONTO r: the pair r does
        LDA \1
        ONTOA
        LDA \1+1
        ONTOA
        ENDM
        MACRO OFF               ; OFF r,n: r = the two bytes n above SP. (SP has gone down below them already)
        BYTE SPL,\2
        STA \1
        BYTE SPL,\2+1
        STA \1+1
        ENDM
; ---- cells. A new one is at FREE, if that is marked as free. The three steps are NEWCELL, CELLPAGE, and then INTO for its two
;      halves in turn: FREE goes along with them, and so it ends on the next cell. MADE r: r = the cell that was made.
        MACRO NEWCELL           ; NEWCELL a: is FREE a cell that can be used? If not, go to a: CALL FINDCELL, and come back
        IF STRESS
        JMP \1
        ELSE
        LDA FREE+
        JZ  \1                  ; (0 is: that was the last of its page, and FREE+1 has not moved on yet)
        LMPA
        SHR A
        JNC \1
        ENDIF
        ENDM
        MACRO CELLPAGE          ; as ROOM4 does for the stack
        LDA FREE+1
        LML FREE,#>SCR
        STA M+
        STA M+
        STA M+
        STA M+
        ENDM
        MACRO INTOA             ; INTOA: A is the cell's next byte
        LML FREE,#>SCR
        LMH M+
        STA M+
        INC FREE
        ENDM
        MACRO INTO              ; INTO r: the pair r is its next half
        LDA \1
        INTOA
        LDA \1+1
        INTOA
        ENDM
        MACRO INTOC             ; INTOC a,b: these two bytes are
        LML FREE,#>SCR
        LMH M+
        STI #\1
        STI #\2
        LDA #2
        ADDS FREE
        ENDM
        MACRO FLIP              ; FLIP: the collector turns over bit 0 of the cell at MAR, and MAR goes on to the next cell
        LDA #1
        XORS M+
        INM
        INM
        INM
        ENDM
        MACRO MADE              ; MADE r: r = the cell that INTO has just filled
        LDA FREE
        SUB #4                  ; (0 less 4 is $FC, in the page that FREE+1 still says)
        STA \1
        LDA FREE+1
        STA \1+1
        ENDM
; ---- the short stack: see WAIT
        MACRO WAIT              ; WAIT a: the next value goes to a, which is a PLACE
        LDA #@\1
        STA (HP)
        INC HP
        ENDM
        MACRO DONE              ; V is the value: on to whatever waits for it
        DEC HP                  ; (this leaves MAR on the cell that HP now points at)
        DISP
        ENDM
        MACRO ALONE             ; ALONE a: does nothing wait but BACK0? If something does, go to a: CALL SPILL, and come back
        LDA HP
        XOR #WAIT1
        JNZ \1
        ENDM
; ---- the list machine
        MACRO REGS              ; REGS a,b: the registers that LOAD, STORE and MOVE are to work on.
        LDM OA                  ;   LOAD: a = the two bytes at b + A.   STORE: the two at a + A = b.   MOVE: a = b
        STI #\1
        STI #\2
        ENDM
        MACRO OPND              ; A = this instruction's byte number \1: 1 is the first after its code.
        LDA IPL                 ;   (An instruction never lies across two pages: see the core)
        INM
        ADD #\1
        LMPA
        ENDM
        MACRO OPS2              ; The two registers of an instruction that names two: OA and OB.
        LDA M+                  ;   (When a handler starts, MAR is on the instruction's second
        STA OA                  ;   byte: DISP left it there.)
        OPND 2
        STA OB
        ENDM
        MACRO TOCORE            ; TOCORE a: what comes next is written in the core, at a
        LDM IPL
        STI #<\1-1
        STI #>\1-1
        JMP NEXT
        ENDM

        MACRO CORE              ; CORE a: a special form whose code is in the core, at a
        LDM IPL
        STI #<\1-1
        STI #>\1-1
        JMP CORE1
        ENDM
        MACRO NUMBERS           ; NUMBERS a,b: T and V are both numbers. If T is not, go to a, and if V is not, to b
        FIRST T
        XOR #NUMBER_
        JNZ \1
        FIRST V
        XOR #NUMBER_
        JNZ \2
        ENDM
        MACRO TAKEN             ; TAKEN r,s: M and N = the 16 bits of r, D the high byte of s's, and A the low one
        BYTE \1,3
        STA M
        BYTE \2,3
        STA D
        BYTE \1,2
        STA N
        BYTE \2,2
        ENDM
        MACRO SDGET             ; what the card's routines ask of this ROM. The next byte to write
        LDA SDY                 ;   is the one at SDY,
        INM
        LMPA
        JMP \1
        ENDM
        MACRO SDPUT             ;   a byte that was read goes to where SDY points (through a
        LDA SDY+1               ;   pointer),
        LML SDY,#>SCR           ;   (the top says how)
        STA M+
        LDA SDT
        LML SDY,#>SCR
        LMH M+
        STA M+
        ENDM
        MACRO SDSTEP            ;   then SDY moves on,
        LDA #1
        ADDS SDY
        LDA #0
        ADCS SDY+1
        ENDM
        MACRO SDPTR             ;   and every sector goes by way of SDBUF
        LDM SDY
        STI #<SDBUF
        STI #>SDBUF
        ENDM
        MACRO SDDPTR
        ENDM

        JMP RESET               ; power on. (RESET is at the end: it is mostly text to store)

; The jumps to these are short where one of them is in the same page:
        TWINS HEAD,HEAD_1
        TWINS FNARGS,FNARGS_1
        TWINS BADT,BADT_1
        TWINS BADT2,BADT2_1
        TWINS BADX,BADX_1,BADX_2,BADX_3

; ============================================================
;  The evaluator
;
;  Works out E among the variables ENV, and leaves what it comes to in V.
;
;  Working out (+ (car x) 1) means that something has to wait: + waits for what (car x) comes to. And car may be waiting
;  for something in its turn, and so on down. A routine of the real machine cannot call itself, for CALL keeps the way
;  back in two cells of the routine's own. So whatever waits puts one byte on the SHORT STACK, in page $FE: the PLACE, for DISP, where
;  the value is wanted. That is WAIT. Whoever has a value ends with DONE, which takes the last of those bytes off and jumps there.
;
;  What waits may need registers when its turn comes: IF needs X, the rest of its form, and ENV. As long as only simple
;  things are worked out in between, as in (if (< n 2) ...), nobody touches those, and there is nothing to save. Simple is: a name, a number,
;  or a function that is built in, of things that are simple. They change V, E, T, N, M and H, and no other register.
;  Whatever does change X, ENV, F or Y first sees to it that it is ALONE. If anything waits, SPILL moves it all to the
;  LONG STACK in RAM, each byte with the registers that it needs. Then the short stack is empty but for its first byte,
;  BACK0, and that is where the long stack is taken up again.
;
;  The busy parts stand in pages of their own, ten of them, each part with what it jumps to most: a jump inside a page is a
;  step shorter than one to another page. A page starts with ORG, and its pieces stand in it as they are written. Everything
;  else is LOOSE, and the assembler puts it where there is room.
; ============================================================

; ============================================================
;  Page 0. What waits: the two stacks
; ============================================================
; ---- BACK: nothing waits on the short stack: on with what waits on the long one. The last thing on it is the address of a
;      byte that says where to. There are two kinds. If it is in the core, that is an instruction, I_CAME, which carries on
;      there. If it is in the page BACKS, SPILL put it there. Its low byte is the place that waits, and byte n of
;      the page is n itself: straight there. Or, where registers were saved, it is the place of the routine that brings
;      them back, and that then jumps to n.
        PLACE
BACK0:  LDM HP                  ; (DONE has just taken the short stack's first byte, and that stays)
        STI #WAIT1
BACK:   LDA #-2
        ADDS SPL                ; A = SPL, and MAR is on SPH
        JNC BACKDN              ; (after adding -2 the carry is on when nothing was borrowed)
        LMPA
        LMPD                    ; MAR = that address, and A = its low byte
BACKDN: CALL LOWER,BACK         ; (what is wanted is in the page below)
; ---- And back. BACK comes here with A = the place that waited, for which these registers were saved.
        PLACE
RESTXE: STA H
        LDA #-4
        ADDS SPL                ; (they are in one page, all of them: see ROOM2)
        OFF X,0
        OFF ENV,2
        LDM H
        DISP
        PLACE
RESTX:  STA H
        LDA #-2
        ADDS SPL
        OFF X,0
        LDM H
        DISP
; ---- SPILL: everything that waits on the short stack goes to the long one, the first first. What has to be saved with a
;      byte says byte n of the page SAVES, for the byte n: for a built-in function nothing, since what it waits for is all
;      that it needs.
SPILL:  LDM WP
        STI #WAIT1
SPILL1: LML WP
        LDA M+
        LML A,#>SAVES
        LDA M+
        JZ  SAVE0
        SUB #WITHXE
        JZ  SAVEXE
        SUB #WITHALL-WITHXE
        JZ  SAVEALL
        SUB #WITHX-WITHALL
        JZ  SAVEX
        SUB #WITHFY-WITHX
        JZ  SAVEFY
SAVEF:  ROOM4 SAVEFN            ; F
        ONTO F
SPILL8: LML WP                  ; the byte itself, and the page BACKS
        LDA M+
        ONTOA
        LDA #>BACKS
        ONTOA
        INC WP
        XOR HP
        JNZ SPILL1
        LDM HP
        STI #WAIT1
        RET SPILL
SAVEXE: ROOM6 SAVEXEN           ; X and ENV
        ONTO X
        ONTO ENV
        JMP SPILL8
SAVE0:  ROOM2 SAVE0N            ; nothing but the byte
        JMP SPILL8

; ============================================================
;  Page 1. EVAL and FORM: what kind of thing E is, and the functions of one argument and of two
; ============================================================
        ORG  $0100
; ---- EVAL: V = what E comes to
        PLACE
EVAL:   KINDE FORM
        CALL ATOM,VALUE         ; (this comes back to VALUE)
VALUE:  DONE

; ---- FORM: E is a list. What its first thing stands for says what to do with the rest.
;      Nearly always that is a name that no frame has. Then the chain goes from E to the name, and from the second half of
;      that to the function.
FORM:   LDA E+
        LMPA
        LMPA                    ; the kind of the first thing
        AND #LOCAL_+SYMBOL_
        XOR #SYMBOL_
        JNZ HEAD                ; no name, or one that may be in a frame
        INM
        LDA M+
        LMPA                    ; the kind of what it stands for
        AND #$32
        XOR #2
        JNZ FORM1
        DISP                    ; its place, if it is not a function that is built in: a special form goes to its own code,
                                ;   a closure to CLOS, a macro to MAC, and what cannot be called to NOTFN
FORM1:  SUB #$10
        JZ  FN1
        SUB #$10
        JZ  FN2
        XOR #$10
        JZ  FNARGS
        JMP NOTFN1              ; a cons
; ---- FN1: a function of one argument, and FN2: one of two. They have their arguments in V, or in T and V, and they end with DONE.
;      Only what is right is done here. If there are more arguments or fewer, it is left to ARGS, before anything is worked
;      out: an error comes after all the arguments, and those may do things of their own.
FN1:    LDA M+
        STA H                   ; the function's place
        HALF2 T,E               ; T = the arguments
        JZ  FNARGS              ; none
        BYTE T,3
        JNZ FNARGS              ; more than one
        FIRST T
        STA E
        AND #2
        JNZ BADT
        BYTE T,1
        STA E+1                 ; E = the argument
        KINDE FN1A
        CALL ATOM
FN1GO:  LDM H
        DISP
FN2:    LDA M+
        STA H
        HALF2 T,E
        JZ  FNARGS              ; no arguments
        LDA T+
        ADD #2
        LMPA
        ADD #3
        LMPA
        JNZ FNARGS              ; more than two
        BYTE T,3
        JZ  FNARGS              ; only one
        FIRST T
        STA E
        AND #2
        JNZ BADT
        BYTE T,1
        STA E+1                 ; E = the first
        KINDE FN2A
        CALL ATOM
        LDA T+
        ADD #2
        LMPA
        LMPA
        STA E
        AND #2
        JNZ BADT2
        LDA T+
        ADD #2
        LMPA
        LMP
        INM
        LDA M+
        STA E+1                 ; E = the second,
        COPY T,V                ;   and T = what the first came to
        KINDE FN2B
        CALL ATOM
        LDM H
        DISP
HEAD_1: JMP HEAD=               ; (see TWINS)
FNARGS_1: JMP FNARGS=           ; (see TWINS)
BADT_1: JMP BADT=               ; (see TWINS)
BADT2_1: JMP BADT2=             ; (see TWINS)

; ============================================================
;  Page 2. ATOM: the value of a name
; ============================================================
        ORG  $0200
; ---- ATOM: V = the value of E, which is no cons. N is its first byte.
;      A number, a closure and a macro are themselves. A symbol that was never a parameter has the value in its own cell.
;      The variables, ENV, are a chain of frames, the innermost first. A frame is what a call made:
;               (inside . values)       and the closure's inside is (names  the frame outside . body)
;      The frames are looked at only for a symbol that has the mark LOCAL_. So car and + and a program's own functions are
;      found at once.
ATOM:   LDA N
        JN  ATOM2               ; (LOCAL_ is the top bit)
        SUB #SYMBOL_
        JC  ATOM1
ATOMG:  HALF2 V,E
        XOR #>UNBOUND
        JZ  E_NOVAL
        RET ATOM
ATOM1:  COPY V,E
        RET ATOM
; The first two names of the innermost frame, which most are, are looked at by going along the chain of pointers. From ENV:
; the frame, its first half the inside, whose first half is the names.
ATOM2:  LDA ENV+1
        JZ  ATOMG               ; (outside every function)
        LDA ENV+
        LMPA
        LMPA
        LMPA                    ; the low byte of the first name
        XOR E
        JNZ ATOM3
        LDA ENV+
        LMPA
        LMPA
        LMP
        INM
        LDA M+                  ; and its high byte
        XOR E+1
        JNZ ATOM5
        LDA ENV+                ; it is the first name: so the first value
        ADD #2
        LMPA
        LMPA
        STA V
        AND #2
        JNZ ATOM4               ; (there are no values: this is nil's own first byte)
        LDA ENV+
        ADD #2
        LMPA
        LMP
        INM
        LDA M+
        STA V+1
        RET ATOM
ATOM3:  AND #2                  ; (a low byte divides by 4. So this is on if there are no names, or just a name after a dot:
        JNZ ATOM5               ;   then the byte was the first of a symbol)
        LDA ENV+
        LMPA
        LMPA
        ADD #2
        LMPA
        LMPA                    ; the second name
        XOR E
        JNZ ATOM6
        LDA ENV+
        LMPA
        LMPA
        ADD #2
        LMPA
        LMP
        INM
        LDA M+
        XOR E+1
        JNZ ATOM5
        LDA ENV+
        ADD #2
        LMPA
        ADD #2
        LMPA
        LMPA
        STA V
        AND #2
        JNZ ATOM4
        LDA ENV+
        ADD #2
        LMPA
        ADD #2
        LMPA
        LMP
        INM
        LDA M+
        STA V+1
        RET ATOM
ATOM4:  NILTO V                 ; a parameter that was given no value is nil
        RET ATOM
ATOM5:  CALL FIND,ATOM7         ; any other name: the long way
ATOM6:  AND #2
        JNZ ATOM5               ; (there is no second one)
        CALL FIND/FINDON,ATOM7  ; it may be the third, or a later one
ATOM7:  JNZ ATOMG
        LDA V+1
        JZ  ATOM4
        HEAD1 V
        RET ATOM
E_NOVAL:
        COPY V,E
        LDA #<M_UNBOUND
        JMP ERRV

; ============================================================
;  Page 3. FIND: the same for the names that are further away
; ============================================================
        ORG  $0300
; ---- FIND: where is the value of the symbol E kept, among the frames? A = 0: V is the address of its two bytes (V+1 = 0:
;      it is a parameter that was given no value, and has nowhere to keep one). A not 0: in no frame, so in its own cell.
;      N and M walk along a frame's names. V is the address of the half that holds what is left of the values, and Q is the frame.
FIND:   COPY Q,ENV
FIND1:  LDA Q+1
        JZ  FIND7               ; no frame left
        STA V+1
        LDA Q
        ADD #2
        STA V
        LDA Q
        INM
        LMPA
        LMPA
        STA N
        LDA Q
        INM
        LMPA
        LMP
        INM
        LDA M+
        STA M                   ; N, M = the names
FIND2:  FIRST N
        XOR E
        JNZ FIND3
        BYTE N,1
        XOR E+1
        JZ  FIND5
        LDA #0                  ; (the low bytes were the same, so it is a cons)
FIND3:  AND #2
        JNZ FIND4
        BYTE N,2                ; the next name,
        STA D
        BYTE N,3
        STA M
        LDA D
        STA N
        FIRST V                 ;   and the next value: the second half of the cons that has this one. (With no more values
        STA D                   ;   that is nil, whose second half is nil too)
        BYTE V,1
        STA V+1
        LDA D
        ADD #2
        STA V
        JMP FIND2
FIND4:  LDA N                   ; the names are used up. Is this the name after a dot? (a b . c): c's value is all the
        XOR E                   ;   values that are left
        JNZ FIND6
        LDA M
        XOR E+1
        JNZ FIND6
        LDA #0
        RET FIND
FIND5:  HEAD1 V                 ; found: its value is the first half of the cons that V's half points at
        LDA #0
        RET FIND
FINDON: COPY Q,ENV              ; from the third name of the innermost frame on. (ATOM has looked at the first two.)
        LDA ENV+                ;   N, M = what comes after two names
        LMPA
        LMPA
        ADD #2
        LMPA
        ADD #2
        LMPA
        STA N
        LDA ENV+
        LMPA
        LMPA
        ADD #2
        LMPA
        ADD #3
        LMPA
        STA M
        LDA ENV+                ; V = the address of the half that has what comes after two values
        ADD #2
        LMPA
        ADD #2
        LMPA
        ADD #2
        STA V
        LDA ENV+
        ADD #2
        LMPA
        ADD #3
        LMPA
        STA V+1
        JMP FIND2
FIND6:  LDA Q                   ; the next frame out: the first thing after the inside's names
        INM
        LMPA
        ADD #2
        LMPA
        LMPA
        STA D
        LDA Q
        INM
        LMPA
        ADD #2
        LMPA
        LMP
        INM
        LDA M+
        STA Q+1
        LDA D
        STA Q
        JMP FIND1
FIND7:  LDA #1
        RET FIND

; ============================================================
;  Page 4. cond, and the bodies of functions
; ============================================================
        ORG  $0400
        PLACE
S_COND: CALL MINE               ; (cond (test . body) (test . body) ...). X = the clauses, from the one that is tried
COND1:  LDA X+1
        JZ  RETNIL
        FIRST X                 ; E = the clause
        STA E
        AND #2
        JNZ BADX
        BYTE X,1
        STA E+1
        FIRST E                 ;   and now E = its test
        STA M
        AND #2
        JNZ COND7
        BYTE E,1
        STA E+1
        LDA M
        STA E
COND2:  WAIT COND3
        JMP EVAL
COND7:  LDA E+1                 ; a clause that is no list. ((cond nil) is as (cond (nil)))
        JZ  COND2
        COPY V,E
        JMP NOTLIST
        PLACE
COND3:  LDA V+1
        JNZ COND4
        REST X
        JMP COND1
RETNIL: NILTO V
        JMP BACK
        PLACE
PROGN3: JMP PROGN1
COND4:  LDA X+                  ; X = the clause's body: the second half of the first of X
        LMPA
        ADD #2
        LMPA
        STA M
        LDA X+
        LMPA
        ADD #3
        LMPA
        STA X+1
        LDA M
        STA X
        LDA X+1
        JNZ PROGN1
        JMP BACK                ; it has none: the clause comes to its test
; ---- CALLF: ENV is a call: the cons in front, and the values. Nothing waits on the short stack.
CALLF:  LDA ENV+
        LMPA
        LMPA
        AND #2
        JNZ BUILTIN
; A closure: ENV is its frame just as it is. Its body is worked out there. (Ctrl-C is looked for here: nothing goes on for
; long without calling a closure.)
        LDA LSR
        AND #1
        JNZ CALLF8
CALLF1: LDA ENV+                ; X = the body: the inside's second half's second half
        LMPA
        ADD #2
        LMPA
        ADD #2
        LMPA
        STA X
        LDA ENV+
        LMPA
        ADD #2
        LMPA
        ADD #3
        LMPA
        STA X+1
; ---- PROGN: work out each form of the list X, and V = what the last comes to. Nothing waits for the last one: so a
;      function that ends by calling another, or itself, leaves nothing on the stack.
        JZ  RETNIL
PROGN1: EACHOF BADX,EVAL
        WAIT PROGN3
        JMP EVAL
CALLF8: CALL POLL,CALLF1
BADX_1: JMP BADX=               ; (see TWINS)

; ============================================================
;  Page 5. A call with one argument
; ============================================================
        ORG  $0500
        PLACE
CLOS:   LDA E+                  ; E's first word stands for a closure. T = its inside
        LMPA
        ADD #2
        LMPA
        ADD #2
        LMPA
        STA T
        LDA E+
        LMPA
        ADD #2
        LMPA
        ADD #3
        LMPA
        STA T+1
; ---- ARGS: T is what the cons in front is to name, and the arguments are the rest of the form E.
ARGS:   ALONE ARGS8
ARGS1:  HALF2 X,E
        JZ  ARGS7               ; no arguments
        EACHOF BADX,ARGS2
        JMP ARGS3
ARG1N:  CALL FINDCELL,ARG1B
ARG1M:  CALL FINDCELL,ARG1C
        PLACE
ARG1:   NEWCELL ARG1N
ARG1B:  CELLPAGE
        INTO V
        INTOC <NIL,>NIL
        MADE X
        NEWCELL ARG1M
ARG1C:  CELLPAGE
        INTO F
        INTO X
        MADE ENV
        JMP CALLF
; one argument: its list is made when it has come, and then the cons in front
ARGS2:  COPY F,T
        KINDE ARG1A
        CALL ATOM,ARG1
ARG1A:  WAIT ARG1
        JMP FORM
ARGS8:  CALL SPILL,ARGS1
BADX_2: JMP BADX=               ; (see TWINS)

; ============================================================
;  Page 6. A call with more
; ============================================================
        ORG  $0600
        PLACE
ARGN:   NEWCELL ARGNN           ; an argument has come: V
ARGN1:  LDA Y+1                 ; the end of the list points at a new cell
        LML Y,#>SCR
        STA M+
        STA M+
        LDA FREE
        LML Y,#>SCR
        LMH M+
        STA M+
        INC Y
        LDA FREE+1
        LML Y,#>SCR
        LMH M+
        STA M+
        LDA FREE
        ADD #2
        STA Y
        LDA FREE+1
        STA Y+1
        CELLPAGE
        INTO V
        INTOC <NIL,>NIL
        LDA X+1
        JZ  ARGN2
        EACHX BADX
        JMP ARGS4
ARGN2:  COPY ENV,F
        JMP CALLF
ARGNN:  CALL FINDCELL,ARGN1

ARGS3N: CALL FINDCELL,ARGS31
        PLACE
ARGLAST:                        ; the last argument has come. X was not kept, for nothing is left in it
        NILTO X
        JMP ARGN
; more than one: the cons in front comes first, and each value goes to the end of the list. F is the cons in front, and
; Y the address of the half that is the end.
ARGS3:  NEWCELL ARGS3N
ARGS31: CELLPAGE
        INTO T
        INTOC <NIL,>NIL
        MADE F
        LDA FREE                ; (Y is no value, for it does not divide by 4: the collector passes over it)
        SUB #2
        STA Y
        LDA FREE+1
        STA Y+1
ARGS4:  KINDE ARGS5
        CALL ATOM,ARGN
ARGS5:  LDA X+1
        JZ  ARGS6
        WAIT ARGN
        JMP FORM
ARGS6:  WAIT ARGLAST
        JMP FORM
BADX_3: JMP BADX=               ; (see TWINS)

; ============================================================
;  Page 7. The functions of two when an argument is a form, and what if does with its test
; ============================================================
        ORG  $0700
        PLACE
FN2C:   FIRST X                 ; the first has come: V. X becomes the list of what is left
        REST X
        FIRST X
        STA E
        AND #2
        JNZ BADX
        BYTE X,1
        STA E+1
        KINDE FN2C1
        COPY T,V
        CALL ATOM,VALUE
FN2C1:  COPY X,V                ; the second is a form too
        WAIT FN2D
        JMP FORM
        PLACE
FN2D:   COPY T,X                ; the second has come: V
        DONE                    ; and now the function
IF9:    LDA X+1                 ; (nothing written there: nil)
        JZ  RETNIL
        JMP BADX
FN2A8:  CALL SPILL,FN2A1
FN2B8:  CALL SPILL,FN2B1
        PLACE
IF2:    LDA V+1                 ; the test has come: V
        JNZ IF3
        FIRST X                 ; nil: not the first of X but the second
        AND #2
        JNZ IF9
        REST X
IF3:    FIRST X
        AND #2
        JNZ IF9
        HALF1 E,X
        JMP EVAL
FN2A:   ALONE FN2A8             ; the first is a form. The function waits, and FN2C, which has the arguments in X
FN2A1:  LDA H
        STA (HP)
        INC HP
        COPY X,T
        WAIT FN2C
        JMP FORM
FN2B:   ALONE FN2B8             ; the first was simple, and the second is a form
FN2B1:  LDA H
        STA (HP)
        INC HP
        COPY X,T
        WAIT FN2D               ; FN2D has the first one's value in X
        JMP FORM
BADT2:  REST T                  ; an argument list that ends with something else than nil
BADT:   COPY V,T
        JMP NOTLIST
BADX:   COPY V,X
NOTLIST:
        LDA #<M_NOTLIST
        JMP ERRV

; ============================================================
;  Page 8. Numbers
; ============================================================
        ORG  $0800
        PLACE
ADD_:   NUMBERS NOTNUMT,NOTNUM  ; (+ x y)
        TAKEN V,T
        ADDS N
        LDA D
        ADC M
        STA M
; ---- RETNUM: V = the number N and M. From 0 to 63 it is one of those that lie ready in the page SMALL, number n at 4n: most
;      numbers in a program are small, and this takes a third of the time and no cell. Any other is a new cell.
RETNUM: LDA M
        JNZ RETNUM2
        LDA N
        SUB #64
        JNC RETNUM2
        LDA N
        ADD A
        ADD A
        STA V
        LDA #>SMALL
        STA V+1
        DONE
TRUE:   LDM V
        STI #<S_T
        STI #>S_T
        DONE
FALSE:  NILTO V
        DONE
NOTNUMT:
        COPY V,T
NOTNUM: LDA #<M_NOTNUM
        JMP ERRV
        PLACE
SUB_:   NUMBERS NOTNUMT,NOTNUM  ; (- x y)
        TAKEN V,T
        SUB N
        STA N
        LDA D
        SBB M
        STA M
        JMP RETNUM
        PLACE
EQ:     LDA T                   ; (eq x y): the same thing, or two numbers that are equal
        XOR V
        JNZ EQ1
        LDA T+1
        XOR V+1
        JZ  TRUE
EQ1:    LDA V+1                 ; (0 to 63 are always the ready-made ones: so if y is one of those, x is another number)
        XOR #>SMALL
        JZ  FALSE
        FIRST T
        XOR #NUMBER_
        JNZ FALSE
        FIRST V
        XOR #NUMBER_
        JNZ FALSE
        BYTE T,2
        STA N
        BYTE V,2
        XOR N
        JNZ FALSE
        BYTE T,3
        STA N
        BYTE V,3
        XOR N
        JNZ FALSE
        JMP TRUE

; ============================================================
;  Page 9. MARK
; ============================================================
        ORG  $0900
; ---- MARK: mark the cell C, and every cell that can be reached from it.
;      There is no stack to remember the way back on: a list can be as deep as there are cells.
;      So the way back is kept in the cells themselves. Going down into a cell by one of its
;      halves, that half is made to point back at where we came from (P), with its bit 0 on.
;      Coming back up, it is put right again. This is Deutsch, Schorr and Waite's trick.
;        A cons is gone down by its first half, then by its second. While the first half holds
;      the way back, bit 0 of the first byte is on anyway: it is the mark. While the second
;      holds it, bit 0 of the third byte says so.
;        A closure or a macro has only a second half to go down. And no half is gone down that holds a symbol, or a cell that
;      has its mark already.
MARK:   LDM P+1
        STI #0                  ; no way back yet
MDOWN:  FIRST C
        SHR A
        JC  MUP                 ; marked: we have been here
        LDA C+
        LMP
        INC M+                  ; mark it. A = its first byte, with the mark
        XOR #NUMBER_+1
        JZ  MUP                 ; a number: nothing inside
        XOR #NUMBER_+1
        AND #2
        JNZ MDOWN2              ; a closure or a macro
        BYTE C,1                ; a cons. T = its first half
        STA T+1
        SUB #>HEAP
        JC  MDOWN2              ; a symbol
        FIRST C
        SUB #1                  ; (without the mark)
        STA T
        FIRST T
        XOR #NUMBER_
        JZ  MDOWN3
        SHR A                   ; (NUMBER_ has bit 0 off, so the XOR left the mark as it was)
        JC  MDOWN2              ; marked already
        LDA C+1                 ; (through a pointer: see the top)
        LML C,#>SCR
        STA M+
        STA M+
        LDA P                   ; that half is now the way back, with its bit 0 on
        ADD #1
        LML C,#>SCR
        LMH M+
        STA M+
        INC C
        LDA P+1
        LML C,#>SCR
        LMH M+
        STA M+
        LDA C                   ; and down
        SUB #1
        STA P
        LDA C+1
        STA P+1
        COPY C,T
        JMP MDOWN
MDOWN3: LDA T+                  ; a number, without a mark: it gets one, and there is no need to go down to it
        LMP
        INC M+
MDOWN2: BYTE C,3                ; T = the second half
        STA T+1
        SUB #>HEAP
        JC  MUP
        BYTE C,2
        STA T
        FIRST T
        SHR A
        JC  MUP
        INC C
        INC C
        LDA C+1
        LML C,#>SCR
        STA M+
        STA M+
        LDA P
        ADD #1
        LML C,#>SCR
        LMH M+
        STA M+
        INC C
        LDA P+1
        LML C,#>SCR
        LMH M+
        STA M+
        LDA C
        SUB #3
        STA P
        LDA C+1
        STA P+1
        COPY C,T
        JMP MDOWN
MUP:    LDA P+1                 ; everything from C down is done
        JZ  MDONE               ; no way back: that was all
        BYTE P,3
        STA T+1
        BYTE P,2                ; T = P's second half
        STA T
        SHR A
        JNC MUP2
        INC P                   ; it is the way back: P is done, both halves. Put right
        INC P                   ;   what it pointed at,
        LDA P+1
        LML P,#>SCR
        STA M+
        STA M+
        LDA C
        LML P,#>SCR
        LMH M+
        STA M+
        INC P
        LDA C+1
        LML P,#>SCR
        LMH M+
        STA M+
        LDA P                   ;   and go back up
        SUB #3
        STA C
        LDA P+1
        STA C+1
        LDA T
        SUB #1
        STA P
        LDA T+1
        STA P+1
        JMP MUP
MDONE:  RET MARK

; ============================================================
;  The evaluator's other pieces, which are not so busy: the stacks
; ============================================================
; ---- LOWER: SP goes back to the page below. How far that one was used is in its last byte: see NEWPAGE.
        LOOSE
LOWER:  DEC SPH
        LMH A
        LML #$FF
        LDA M+
        STA SPL
        RET LOWER
        LOOSE
NEWPAGE:                        ; the stack goes on in the next page
        LDA SPH
        LML #$FF,#>SCR
        STA M+
        LDA SPL
        LML #$FF,#>SCR
        LMH M+
        STA M+
        LDM SPL
        STI #0
        INC SPH
        XOR #>STKEND
        JZ  E_DEEP
        RET NEWPAGE

        LOOSE
SAVE0N: CALL NEWPAGE,SAVE0
        LOOSE
SAVEXEN:
        CALL NEWPAGE,SAVEXE
        LOOSE
SAVEX:  ROOM4 SAVEXN            ; X
        ONTO X
        JMP SPILL8
        LOOSE
SAVEXN: CALL NEWPAGE,SAVEX
        LOOSE
SAVEFN: CALL NEWPAGE,SAVEF
        LOOSE
SAVEFY: ROOM6 SAVEFYN           ; F and Y
        ONTO F
        ONTO Y
        JMP SPILL8
        LOOSE
SAVEFYN:
        CALL NEWPAGE,SAVEFY
        LOOSE
SAVEALL:                        ; all four
        ROOM10 SAVEALLN
        ONTO X
        ONTO ENV
        ONTO F
        ONTO Y
        JMP SPILL8
        LOOSE
SAVEALLN:
        CALL NEWPAGE,SAVEALL
        PLACE
RESTF:  STA H
        LDA #-2
        ADDS SPL
        OFF F,0
        LDM H
        DISP
        PLACE
RESTFY: STA H
        LDA #-4
        ADDS SPL
        OFF F,0
        OFF Y,2
        LDM H
        DISP
        PLACE
RESTALL:
        STA H
        LDA #-8
        ADDS SPL
        OFF X,0
        OFF ENV,2
        OFF F,4
        OFF Y,6
        LDM H
        DISP

; ============================================================
;  Calls: what is seldom, and what goes wrong
; ============================================================
        LOOSE
FN1A:   LDA H                   ; it is a form: the function waits for it
        STA (HP)
        INC HP
        JNN FORM
        CALL SPILL,FORM         ; ($80: the short stack is full)
; ---- NOTFN: what the first word of the form E stands for cannot be called.
        PLACE
NOTFN:  JMP NOTFN1
        LOOSE
NOTFN1: HEAD1 E
        HALF2 V,E
NOTFNV: LDA #<M_NOTFN
        JMP ERRV
        PLACE
NOVALUE:                        ; it stands for nothing. (UNBOUND's four bytes send DISP here)
        HEAD1 E
        JMP E_NOVAL

; ---- HEAD: the first thing of the form E is no simple name. Its value is worked out as any other.
        LOOSE
HEAD:   COPY W,E
        HEAD1 E
        KINDE HEAD5
        CALL ATOM
        COPY E,W
; ---- FUNV: V is what the form E calls.
FUNV:   FIRST V
        STA N
        AND #2
        JZ  NOTFNV              ; a cons
        LDA N
        AND #$3F
        XOR #CLOSURE
        JZ  CLOSV
        XOR #12                 ; (6 XOR 10)
        JZ  MACV
        XOR #4                  ; (10 XOR 14)
        JZ  FUNV1
        AND #$30
        JZ  NOTFNV              ; a number
        COPY T,V                ; a function that is built in
        JMP ARGS
        LOOSE
FUNV1:  BYTE V,1                ; a special form, or a name without code
        XOR #@NOTFN
        JZ  NOTFNV
        BYTE V,0
        DISP
        LOOSE
HEAD5:  ALONE HEAD8             ; a form
HEAD6:  COPY X,W
        WAIT HEAD7
        JMP FORM
        LOOSE
HEAD8:  CALL SPILL,HEAD6
        PLACE
HEAD7:  COPY E,X
        JMP FUNV

; ============================================================
;  A call in full: any function, with any number of arguments
;  They go into a list, as they are worked out, and a cons in front of that list says what is called:
;       (inside . values)       for a closure. This is just what a frame is: see ATOM
;       (symbol . values)       for a function that is built in
; ============================================================
        LOOSE
FNARGS: LDA E+                  ; T = the value of the first word of E
        LMPA
        ADD #2
        LMPA
        STA T
        LDA E+
        LMPA
        ADD #3
        LMPA
        STA T+1
        JMP ARGS
        LOOSE
CLOSV:  HALF2 T,V               ; V is a closure
        JMP ARGS
        LOOSE
ARGS7:  NEWCELL ARGS7N          ; none
ARGS71: CELLPAGE
        INTO T
        INTOC <NIL,>NIL
        MADE ENV
        JMP CALLF
        LOOSE
ARGS7N: CALL FINDCELL,ARGS71
; A function that is built in comes here from a call that was not simple, or with a wrong number of arguments. V = the
; function, for the error, and X = the values.
        LOOSE
BUILTIN:
        HALF1 V,ENV
        HALF2 X,ENV
        BYTE V,1
        STA H
        FIRST V
        AND #$30
        XOR #$30
        JZ  FN1GO               ; it looks at X itself
        XOR #$10
        JZ  BUILT2
        LDA X+1                 ; of one argument
        JZ  E_ARGS
        EACHX BADX
        LDA X+1
        JNZ E_ARGS
        COPY V,E
        JMP FN1GO
        LOOSE
BUILT2: LDA X+1                 ; of two
        JZ  E_ARGS
        EACHX BADX
        COPY T,E
        LDA X+1
        JZ  E_ARGS
        EACHX BADX
        LDA X+1
        JNZ E_ARGS
        COPY V,E
        JMP FN1GO
        LOOSE
E_ARGS: LDA #<M_ARGS
        JMP ERRV

; ---- MAC: a macro. Its body is run on the forms as they are written, and what that makes is worked out in their place.
        PLACE
MAC:    JMP MAC0
        LOOSE
MAC0:   COPY W,E
        HEAD1 E
        HALF2 V,E
        COPY E,W
MACV:   HALF2 T,V               ; V is the macro
        ALONE MACV8
MACV1:  HALF2 X,E
        NEWCELL MACV9
MACV2:  CELLPAGE
        INTO T
        INTO X
MACV3:  ROOM4 MACV7             ; ENV waits on the long stack, for MAC1
        ONTO ENV
        LDA #@MAC1
        ONTOA
        LDA #>BACKS
        ONTOA
        MADE ENV
        JMP CALLF
        LOOSE
MACV7:  CALL NEWPAGE,MACV3
        LOOSE
MACV8:  CALL SPILL,MACV1
        LOOSE
MACV9:  CALL FINDCELL,MACV2
        PLACE
MAC1:   LDA #-2
        ADDS SPL
        OFF ENV,0
        COPY E,V
        JMP EVAL

; ============================================================
;  The special forms. Each starts with E = the whole form
; ============================================================
; ---- MINE: X = the rest of the form E, for a special form that keeps it there. What waits goes to the long stack first.
        LOOSE
MINE:   ALONE MINE8
MINE1:  HALF2 X,E
        RET MINE
        LOOSE
MINE8:  CALL SPILL,MINE1
; ---- EACH9: X is no cons, where EACHX wanted one. nil is as good as (nil . nil): the first thing of nothing is nil.
        LOOSE
EACH9:  LDA X+1
        JNZ BADX
        NILTO E
        RET EACH9
        PLACE
S_QUOTE:                        ; (quote x)
        HALF2 V,E
        JMP CAR
        PLACE
S_PROGN:                        ; (progn a b c)
        CALL MINE
        LDA X+1
        JZ  RETNIL
        JMP PROGN1
        PLACE
S_IF:   CALL MINE               ; (if test then else)
        EACHX IF8
IF1:    WAIT IF2
        JMP EVAL
        LOOSE
IF8:    CALL EACH9,IF1
        PLACE
S_AND:  CALL MINE               ; (and a b ...): the first that is nil, or else the last
        LDA X+1
        JZ  RETT
AND1:   EACHOF BADX,EVAL        ; (nothing waits for the last one)
        WAIT AND3
        JMP EVAL
        PLACE
AND3:   LDA V+1
        JNZ AND1
        JMP BACK
        LOOSE
RETT:   LDM V
        STI #<S_T
        STI #>S_T
        JMP BACK
        PLACE
S_OR:   CALL MINE               ; (or a b ...): the first that is not nil, or else nil
        LDA X+1
        JZ  RETNIL
OR1:    EACHOF BADX,EVAL
        WAIT OR3
        JMP EVAL
        PLACE
OR3:    LDA V+1
        JZ  OR1
        JMP BACK
        PLACE
S_SETQ: CALL MINE               ; (setq name value)
        LDA X+1
        JZ  SETQ7
        FIRST X
        AND #2
        JNZ BADX
        BYTE X,3                ; E = the value: the first of the second half
        JZ  SETQ7
        STA E+1
        BYTE X,2
        STA E
        FIRST E
        AND #2
        JNZ SETQ8
        HEAD1 E
SETQ1:  WAIT SETQ2
        JMP EVAL
        LOOSE
SETQ7:  NILTO E
        JMP SETQ1
        LOOSE
SETQ8:  COPY X,E
        JMP BADX
        PLACE
SETQ2:  JMP SETQ20              ; it has come
        LOOSE
SETQ20: LDA X+1
        JZ  SETQ9
        HEAD1 X
SETQ9:  LDM OB                  ; X = the name
        STI #X
        CALL ISNAME
        COPY E,X
        COPY T,V
        CALL FIND
        JZ  SETQ3
        COPY V,E                ; in no frame: in its own cell
        INC V
        INC V
        CALL OWN                ;   (and the person gave it that)
SETQ3:  LDA V+1
        JZ  SETQ4               ; (a parameter that was given no value has nowhere to keep one)
        LML V,#>SCR             ; (through a pointer: see the top)
        STA M+
        STA M+
        LDA T
        LML V,#>SCR
        LMH M+
        STA M+
        INC V
        LDA T+1
        LML V,#>SCR
        LMH M+
        STA M+
SETQ4:  COPY V,T
        JMP BACK
; These are written in the core. X = the rest of the form there.
        LOOSE
CORE1:  CALL MINE,NEXT
        PLACE
S_DEFINE:
        CORE C_DEFINE
        PLACE
S_LAMBDA:                       ; (lambda parameters . body): a closure, which keeps the variables of now
        CALL MINE
        CALL LAMBDA,BACK
        PLACE
S_MACRO:                        ; (macro parameters . body)
        CALL MINE
        CALL INSIDE
        NEWCELL MACRO9
MACRO1: CELLPAGE
        INTOC MACRO_,@MAC
        INTO T
        MADE V
        JMP BACK
        LOOSE
MACRO9: CALL FINDCELL,MACRO1
; ---- LAMBDA: V = a closure with the list X = (parameters . body)
        LOOSE
LAMBDA: CALL INSIDE
        NEWCELL LAMBDA9
LAMBDA1:
        CELLPAGE
        INTOC CLOSURE,@CLOS
        INTO T
        MADE V
        RET LAMBDA
        LOOSE
LAMBDA9:
        CALL FINDCELL,LAMBDA1
; ---- INSIDE: T = what a closure or a macro keeps, (parameters variables . body), of X = (parameters . body). And each
;      parameter gets its mark: see MARKN.
        LOOSE
INSIDE: LDA X+1
        JZ  INSIDE7             ; (lambda), and nothing more
        FIRST X
        STA T
        AND #2
        JNZ BADX
        BYTE X,1
        STA T+1                 ; T = the parameters
        COPY Y,T                ;   and Y. F = the body
        HALF2 F,X
INSIDE1:
        LDA T+1
        JZ  INSIDE3             ; that was the last
        FIRST T
        STA N
        AND #2
        JNZ INSIDE2
        BYTE T,1
        STA M
        CALL MARKN
        REST T
        JMP INSIDE1
        LOOSE
INSIDE2:
        COPY N,T                ; a name after a dot
        CALL MARKN
INSIDE3:
        NEWCELL INSIDE8
INSIDE4:
        CELLPAGE
        INTO ENV
        INTO F
        MADE T
        NEWCELL INSIDE9
INSIDE6:
        CELLPAGE
        INTO Y
        INTO T
        MADE T
        RET INSIDE
        LOOSE
INSIDE7:
        LDM Y                   ; its parameters are the symbol of the dot: so that it is printed as (closure), and not as
        STI #<N_DOT             ;   (closure nil), which is (lambda nil)
        STI #>N_DOT
        COPY F,X
        JMP INSIDE3
        LOOSE
INSIDE8:
        CALL FINDCELL,INSIDE4
        LOOSE
INSIDE9:
        CALL FINDCELL,INSIDE6
; ---- MARKN: the symbol N, M gets the mark LOCAL_: from now on ATOM looks for it in the frames. It has to be a name: a
;      parameter cannot be 5, or nil.
        LOOSE
MARKN:  LDA M
        JZ  MARKN2
        FIRST N
        AND #LOCAL_+SYMBOL_
        XOR #LOCAL_+SYMBOL_
        JNZ MARKN1
        RET MARKN               ; it has it
        LOOSE
MARKN1: XOR #LOCAL_
        JNZ MARKN2
        LDA N+
        LMP
        LDA #LOCAL_
        ORS M+
        RET MARKN
        LOOSE
MARKN2: COPY V,N
        LDA #<M_NAME
        JMP ERRV
        PLACE
; ---- let. Its values are worked out one after the other, outside. Each one goes onto the long stack with its name, over the
;      let itself. When the last has come, they are taken off again, the last first, into a list of names and one of values.
;      Those make a frame, just as a call has it.
S_LET:  JMP LET0                ; (let ((name value) ...) . body)
        LOOSE
LET0:   CALL MINE
        LDA X+1
        JZ  RETNIL
        FIRST X
        AND #2
        JNZ BADX
LET1:   ROOM2 LET9
        ONTO X
        HEAD1 X                 ; X = the pairs of a name and a value, from the one that is worked on
LET2:   LDA X+1
        JZ  LET6                ; that was the last
        FIRST X
        STA E
        AND #2
        JNZ BADX
        BYTE X,1
        STA E+1                 ; E = (name value)
        JZ  LET8
        FIRST E
        STA N
        AND #2
        JNZ LET7
        BYTE E,1
        STA M
        CALL MARKN
        REST E                  ; its value is the first of the rest,
        LDA E+1
        JZ  LET3                ;   or nil if there is no rest
        FIRST E
        AND #2
        JNZ LET7
        HEAD1 E
LET3:   WAIT LET4
        JMP EVAL
        PLACE
LET4:   JMP LET40               ; it has come: V
        LOOSE
LET40:  ROOM4 LET4N
        ONTO V
        HALF1 E,X
        HALF1 N,E
        ONTO N
        REST X
        JMP LET2
        LOOSE
LET4N:  CALL NEWPAGE,LET4
        LOOSE
LET6:   LDM Z                   ; Z = the names, and W = the values
        STI #<NIL
        STI #>NIL
        STI #<NIL
        STI #>NIL
LET61:  LDA #-2
        ADDS SPL
        JNC LET6N
        OFF N,0                 ; a name, or, under the first of them, the let itself, which is a cons
        FIRST N
        AND #2
        JZ  LET66
        NEWCELL LET6M
LET62:  CELLPAGE
        INTO N
        INTO Z
        MADE Z
        LDA #-2
        ADDS SPL
        OFF T,0                 ; and its value. (They were put there together: they are in one page)
        NEWCELL LET6P
LET63:  CELLPAGE
        INTO T
        INTO W
        MADE W
        JMP LET61
        LOOSE
LET66:  HALF2 X,N               ; X = the body
        NEWCELL LET6Q
LET67:  CELLPAGE                ; the inside, (names variables . body),
        INTO ENV
        INTO X
        MADE T
        NEWCELL LET6R
LET68:  CELLPAGE
        INTO Z
        INTO T
        MADE T
        NEWCELL LET6S
LET69:  CELLPAGE                ;   and the frame, (inside . values)
        INTO T
        INTO W
        MADE ENV
        LDA X+1
        JZ  RETNIL
        JMP PROGN1
        LOOSE
LET6N:  CALL LOWER,LET61
        LOOSE
LET6M:  CALL FINDCELL,LET62
        LOOSE
LET6P:  CALL FINDCELL,LET63
        LOOSE
LET6Q:  CALL FINDCELL,LET67
        LOOSE
LET6R:  CALL FINDCELL,LET68
        LOOSE
LET6S:  CALL FINDCELL,LET69
        LOOSE
LET7:   COPY V,E                ; no list, where there should be one
        JMP NOTLIST
        LOOSE
LET8:   COPY N,E                ; (nil is no name)
        JMP MARKN2
        LOOSE
LET9:   CALL NEWPAGE,LET1
        PLACE
S_PP:   CORE C_PP

; ============================================================
;  The functions that are built in. One argument is in V, and two are in T and V
; ============================================================
        PLACE
CAR:    FIRST V                 ; (car x)
        STA N
        AND #2
        JNZ CAR9
        BYTE V,1
        STA V+1
        LDA N
        STA V
        DONE
        PLACE
CDR:    FIRST V                 ; (cdr x)
        AND #2
        JNZ CAR9
        REST V
        DONE
        LOOSE
CAR9:   LDA V+1                 ; (of nil: nil)
        JNZ NOTLIST
        DONE
        PLACE
ATOM_:  FIRST V                 ; (atom x)
        AND #2
        JNZ TRUE
        JMP FALSE
        PLACE
NULL:   LDA V+1                 ; (null x) and (not x)
        JZ  TRUE
        JMP FALSE
        PLACE
NUMBERP:                        ; (number x)
        FIRST V
        XOR #NUMBER_
        JZ  TRUE
        JMP FALSE
        PLACE
CONS_:  NEWCELL CONS9           ; (cons x y)
CONS1:  CELLPAGE
        INTO T
        INTO V
        MADE V
        DONE
        LOOSE
CONS9:  CALL FINDCELL,CONS1
        PLACE
RPLACA: LDA T                   ; (rplaca cons x): its first half becomes x
        STA N
        JMP RPLAC
        PLACE
RPLACD: LDA T                   ; (rplacd cons x): its second half does
        ADD #2
        STA N
RPLAC:  FIRST T                 ; N = the low byte of where
        AND #2
        JNZ BADT
        LDA T+1
        LML N,#>SCR
        STA M+
        STA M+
        LDA V
        LML N,#>SCR
        LMH M+
        STA M+
        INC N
        LDA V+1
        LML N,#>SCR
        LMH M+
        STA M+
        COPY V,T
        DONE

; ---- numbers
        LOOSE
RETNUM2:
        CALL NEWNUM/BIGNUM,VALUE
; ---- NEWNUM: the same, for whoever CALLs it. BIGNUM makes a new cell for any number
        LOOSE
NEWNUM: LDA M
        JNZ BIGNUM
        LDA N
        SUB #64
        JNC BIGNUM
        LDA N
        ADD A
        ADD A
        STA V
        LDA #>SMALL
        STA V+1
        RET NEWNUM
        LOOSE
BIGNUM: NEWCELL BIGNUM9
BIGNUM1:
        CELLPAGE
        INTOC NUMBER_,@NOTFN
        INTO N
        MADE V
        RET NEWNUM
        LOOSE
BIGNUM9:
        CALL FINDCELL,BIGNUM1
        PLACE
LESS:   NUMBERS NOTNUMT,NOTNUM  ; (< x y). Two numbers with signs compare as two without, once the top bit of each is
        TAKEN V,T               ;   turned over
        SUB N
        LDA #$80
        XORS M
        LDA D
        XOR #$80
        SBB M
        JC  TRUE
        JMP FALSE
        PLACE
GREATER:                        ; (> x y) is (< y x)
        FIRST V
        XOR #NUMBER_
        JNZ NOTNUM
        FIRST T
        XOR #NUMBER_
        JNZ NOTNUMT
        TAKEN T,V
        SUB N
        LDA #$80
        XORS M
        LDA D
        XOR #$80
        SBB M
        JC  TRUE
        JMP FALSE
        PLACE
MUL:    JMP MUL0                ; (* x y). T is shifted right, and for each of its bits that is 1, N and M are added to the
        LOOSE                   ;   answer in V, and then doubled
MUL0:   NUMBERS NOTNUMT,NOTNUM
        BYTE V,2
        STA N
        BYTE V,3
        STA M
        BYTE T,2
        STA D
        BYTE T,3
        STA T+1
        LDA D
        STA T
        LDM V
        STI #0
        STI #0
MUL1:   LDA T+1
        ADD #0                  ; (adding 0 clears the carry)
        SHR A
        STA T+1
        LDA T
        SHR A
        STA T
        JNC MUL2
        LDA N
        ADDS V
        LDA M
        ADCS V+1
MUL2:   LDA N
        ADDS N
        LDA M
        ADC A
        STA M
        LDA T
        OR  T+1
        JNZ MUL1
        COPY N,V
        JMP RETNUM
; ---- UDIV: N and M = themselves / T, and V = what is left, all without signs. Sixteen times round: they move left a bit, the top
;      bit goes into V, and if T fits into V it is taken out and the new bottom bit is 1. (With M = 0 the first eight times round
;      would do nothing.)
        LOOSE
UDIV:   LDM V
        STI #0
        STI #0
        LDM CNT
        STI #16
        LDA M
        JNZ UDIV1
        LDA N
        STA M
        LDM N
        STI #0
        LDM CNT
        STI #8
UDIV1:  LDA N
        ADD A
        STA N
        LDA M
        ADC A
        STA M
        LDA V
        ADC A
        STA V
        LDA V+1
        ADC A
        STA V+1
        LDA V
        SUB T
        STA OFF                 ; (not D: a string that goes on in the next line has its length there, and the prompt
                                ;   prints a number)
        LDA V+1
        SBB T+1
        JC  UDIV2
        STA V+1
        LDA OFF
        STA V
        INC N
UDIV2:  DEC CNT
        JNZ UDIV1
        RET UDIV
; ---- DIVMOD: N and M = T / V towards 0, and V = what is left. SQ is the sign of the one, and SGN of the other: what is
;      left takes the sign of the number that was divided.
        LOOSE
DIVMOD: NUMBERS NOTNUMT,NOTNUM
        BYTE T,2
        STA N
        BYTE T,3
        STA M
        STA SGN
        BYTE V,2
        STA T
        BYTE V,3
        STA T+1
        XOR M
        STA SQ
        LDA T
        OR  T+1
        JZ  E_DIV0
        LDA M
        JNN DIVMOD1
        CALL NEGN
DIVMOD1:
        LDA T+1
        JNN DIVMOD2
        LDA #0
        SUBS T
        LDA #0
        SBBS T+1
DIVMOD2:
        CALL UDIV
        RET DIVMOD
        LOOSE
NEGN:   LDA #0                  ; N and M = 0 less themselves
        SUBS N
        LDA #0
        SBBS M
        RET NEGN
        PLACE
DIV:    CALL DIVMOD             ; (/ x y)
        LDA SQ
        JNN RETNUM
RETNEG: CALL NEGN,RETNUM
        PLACE
MOD:    CALL DIVMOD             ; (mod x y): what is left
        COPY N,V
        LDA SGN
        JNN RETNUM
        JMP RETNEG
        PLACE
RANDOM: JMP RAND0               ; (random n): a number from 0 up to n, and not n itself
        LOOSE
RAND0:  FIRST V
        XOR #NUMBER_
        JNZ NOTNUM
        BYTE V,2
        STA T
        BYTE V,3
        STA T+1
        OR  T
        JZ  E_DIV0
        LDA RN
        OR  RN+1
        JNZ RANDOM1
        LDM RN                  ; (0 would stay 0 for ever)
        STI #1
RANDOM1:
        LDA RN+1                ; x = x XOR (x shifted left 7). That is x shifted left 8 and
        SHR A                   ;   back 1, so each byte takes a bit from the byte above it
        LDA RN
        SHR A
        XORS RN+1
        LDA #0
        SHR A
        XORS RN
        LDA RN+1                ; x = x XOR (x shifted right 9). (The carry is 0 here.)
        SHR A
        XORS RN
        STA N
        XORS RN+1               ; x = x XOR (x shifted left 8)
        STA M
        CALL UDIV               ; what is left of x / n
        COPY N,V
        JMP RETNUM

; ---- the functions that need more: the screen, the keyboard, the card, and the core. Those that go to the core, or that
;      work something out, see to it that nothing waits on the short stack.
        PLACE
EMITN:  FIRST V                 ; (emit n): the character whose number is n
        XOR #NUMBER_
        JNZ NOTNUM
        BYTE V,2
        CALL EMIT,VALUE
        PLACE
TERPRI: LDA X+1                 ; (terpri). A function of no arguments sees for itself that it was given none
        JNZ E_ARGS
        CALL CRLF,FALSE
        PLACE
KEYP:   LDA X+1                 ; (key): the number of a key that has been pressed, or nil. It does not wait
        JNZ E_ARGS
        CALL GETKEY
        JZ  FALSE
        XOR #3
        JZ  E_BREAK
        XOR #3
        STA N
        LDM M
        STI #0
        JMP RETNUM
        PLACE
READ_:  LDA X+1                 ; (read)
        JNZ E_ARGS
        TOCORE READ
        LOOSE
ALONEV: ALONE ALONEV8           ; X = the argument, for the core, and nothing waits on the short stack
ALONEV1:
        COPY X,V
        RET ALONEV
        LOOSE
ALONEV8:
        CALL SPILL,ALONEV1
        PLACE
PRINT:  CALL ALONEV             ; (print x)
        TOCORE C_PRINT
        PLACE
PRINC:  CALL ALONEV             ; (princ x)
        TOCORE C_PRINC
        PLACE
SAVE:   CALL ALONEV             ; (save "NAME")
        TOCORE C_SAVE
        PLACE
EVAL_:  CALL ALONEV             ; (eval x): outside every function
        COPY E,X
        NILTO ENV
        JMP EVAL
        PLACE
APPLY:  JMP APPLY0              ; (a place has 32 bytes before the next: what is long and not busy goes elsewhere)
        LOOSE
APPLY0: ALONE APPLY8            ; (apply f list): a call with the things of a list for values. T = f, and V = the list
APPLY1: COPY X,V
        COPY W,T
        NEWCELL APPLY9          ; the cons in front, with nothing in its first half yet: see ARGS
APPLY2: CELLPAGE
        INTOC <NIL,>NIL
        INTOC <NIL,>NIL
        MADE F
        LDA FREE
        SUB #2
        STA Y
        LDA FREE+1
        STA Y+1
        LDA X+1
        JZ  APPLY4
APPLY3: EACHX BADX              ; the list is copied
        NEWCELL APPLYN
APPLY31:
        LDA Y+1
        LML Y,#>SCR
        STA M+
        STA M+
        LDA FREE
        LML Y,#>SCR
        LMH M+
        STA M+
        INC Y
        LDA FREE+1
        LML Y,#>SCR
        LMH M+
        STA M+
        LDA FREE
        ADD #2
        STA Y
        LDA FREE+1
        STA Y+1
        CELLPAGE
        INTO E
        INTOC <NIL,>NIL
        LDA X+1
        JNZ APPLY3
APPLY4: COPY V,W                ; what is called?
        FIRST V
        STA N
        AND #2
        JZ  NOTFNV              ; a cons
        LDA N
        AND #$3F
        XOR #CLOSURE
        JZ  APPLY5
        SUB #$18                ; (FUN1 XOR CLOSURE) a macro, a number, a special form or a name that has no code
        JC  NOTFNV
        COPY T,V
        JMP APPLY6
        LOOSE
APPLY5: HALF2 T,V
APPLY6: COPY N,F                ; it goes into the first half of the cons in front
        LDA M
        LML N,#>SCR
        STA M+
        STA M+
        LDA T
        LML N,#>SCR
        LMH M+
        STA M+
        INC N
        LDA T+1
        LML N,#>SCR
        LMH M+
        STA M+
        COPY ENV,F
        JMP CALLF
        LOOSE
APPLY8: CALL SPILL,APPLY1
        LOOSE
APPLY9: CALL FINDCELL,APPLY2
        LOOSE
APPLYN: CALL FINDCELL,APPLY31

; ============================================================
;  The list machine: its inner loop
;  IP points at the instruction being done, and is stepped before the next is fetched. So a
;  place to carry on from is kept as one less than its address, as in B8Script. NEXT1, NEXT2
;  and NEXT3 are for an instruction that had one, two or three bytes after its code.
; ============================================================
        LOOSE
NEXT2:  LDA #3
        JMP NEXTA
        LOOSE
NEXT1:  LDA #2
NEXTA:  ADDS IPL                ; IPL = IPL + A, and MAR is now on IPH
        LMPD                    ; the byte there is the whole jump: its handler's place
        LOOSE
NEXT:   INC IPL
        LMPD
; ---- TAKE1, TAKE2: an instruction's jump is taken. Its last byte is where to: the low byte
;      of that address less one, in this same page.
        LOOSE
TAKE2:  OPND 2
        STA IPL
        JMP NEXT
        LOOSE
TAKE1:  OPND 1
        STA IPL
        JMP NEXT

; ============================================================
;  Its registers: any pair of cells, by the number of the first
; ============================================================
; ---- LOAD: the register OA = the two bytes at (the register OB) + A. A is 0 for a cell's
;      first half and 2 for its second. OA and OB may be the same register.
        LOOSE
LOAD:   STA OFF
        LML OB
        ADD M+                  ; A = the low byte of where. (It does not carry: the pointer divides by 4)
        LMPA
        STA N                   ; the low byte
        LDA OFF
        ADD #1
        LML OB
        ADD M+
        LMPA                    ; the high byte
        LML OA
        INM
        STA M+
        LDA N
        LML OA
        STA M+
        RET LOAD
; ---- STORE: the two bytes at (the register OA) + A = the register OB.
        LOOSE
STORE:  LML OA
        ADD M+
        STA N                   ; N = the low byte of where
        LML OA
        INM
        LDA M+
        LML N,#>SCR             ; (through a pointer: see the top)
        STA M+
        STA M+
        LML OB
        LDA M+
        LML N,#>SCR
        LMH M+
        STA M+
        INC N
        LML OB
        INM
        LDA M+
        LML N,#>SCR
        LMH M+
        STA M+
        RET STORE
; ---- MOVE: the register OA = the register OB.
        LOOSE
MOVE:   LML OB
        LDA M+
        LML OA
        STA M+
        LML OB
        INM
        LDA M+
        LML OA
        INM
        STA M+
        RET MOVE
; ---- PUSHR: the register OB goes on the long stack. POPR: the register OA comes off it.
        LOOSE
PUSHR:  ROOM2 PUSHR9
        LML OB
        LDA M+
        ONTOA
        LML OB
        INM
        LDA M+
        ONTOA
        RET PUSHR
        LOOSE
PUSHR9: CALL NEWPAGE,PUSHR
        LOOSE
POPR:   LDA #-2
        ADDS SPL                ; (A = SPL, and MAR is on SPH)
        JNC POPR9               ; (after adding -2 the carry is on when nothing was borrowed)
        LMPA                    ; the low byte
        LML OA
        STA M+
        BYTE SPL,1              ; the high byte
        LML OA
        INM
        STA M+
        RET POPR
        LOOSE
POPR9:  CALL LOWER,POPR
; ---- TYPEOF: what kind of thing is in the register OB? A = 0 a cons, 1 a symbol (nil is one),
;      2 a number, 6 a closure, 10 a macro.
        LOOSE
TYPEOF: LML OB
        LDA M+
        LMPA
        STA CH
        AND #2
        JZ  TYPE9
        LDA CH
        SUB #SYMBOL_
        JC  TYPE8
        LDA #1
        RET TYPEOF
        LOOSE
TYPE8:  LDA CH
TYPE9:  RET TYPEOF
; ---- PAIR: the register OB must hold a list. A = 0: it is a cons. Not 0: it is nil. Anything else is an error.
        LOOSE
PAIR:   LML OB
        LDA M+
        LMPA
        AND #2
        JZ  PAIR9
        LML OB
        INM
        LDA M+
        JNZ PAIR1
        LDA #1
PAIR9:  RET PAIR
        LOOSE
PAIR1:  LDM OA
        STI #V
        CALL MOVE               ; V = the thing, for the message
        JMP NOTLIST
; ============================================================
;  The instructions: moving things
; ============================================================
        PLACE
I_SET:  OPS2                    ; SET d,s: d = s
        CALL MOVE,NEXT2
        PLACE
I_CAR:  OPS2                    ; CAR d,s: d = the first half of the list s. (Of nil: nil.)
        CALL PAIR
        JNZ CAR0
        CALL LOAD,NEXT2
        LOOSE
CAR0:   LML OA
        STI #<NIL
        STI #>NIL
        JMP NEXT2
        PLACE
I_CDR:  OPS2                    ; CDR d,s: d = its second half. (nil's second half is nil: its value)
        CALL PAIR
        LDA #2
        CALL LOAD,NEXT2
        PLACE
I_INSIDE:                       ; INSIDE d,s: d = what the closure or macro s keeps, (parameters variables . body),
        OPS2                    ;   or the value of the symbol s
        LDA #2
        CALL LOAD,NEXT2
        PLACE
I_NEXTX:                        ; NEXTX: E = the first of the list X, and X = the rest of it
        EACHX NEXTX8
        JMP NEXT
        LOOSE
NEXTX8: CALL EACH9,NEXT
        PLACE
I_PUSH: LDA M+                  ; PUSH r
        STA OB
        CALL PUSHR,NEXT1
        PLACE
I_POP:  LDA M+                  ; POP r
        STA OA
        CALL POPR,NEXT1
        PLACE
I_SAVEX:                        ; SAVEX: X and ENV go on the stack, for something that will change them
        ROOM4 SAVEX9
        ONTO X
        ONTO ENV
        JMP NEXT
        LOOSE
SAVEX9: CALL NEWPAGE,I_SAVEX
        PLACE
I_RESTX:                        ; RESTX: and come back
        LDA #-4
        ADDS SPL
        JNC RESTX9
RESTX1: OFF X,0
        OFF ENV,2
        JMP NEXT
        LOOSE
RESTX9: CALL LOWER
        LDA #-4
        ADDS SPL
        JMP RESTX1
        PLACE
I_CONS: OPS2                    ; CONS d,s: d = a new cons of s and d. (s goes on the front of the list d.)
        NEWCELL CONSR9
CONSR1: CELLPAGE
        LML OB
        LDA M+
        INTOA
        LML OB
        INM
        LDA M+
        INTOA
        LML OA
        LDA M+
        INTOA
        LML OA
        INM
        LDA M+
        INTOA
        LDA FREE+1
        LML OA
        INM
        STA M+
        LDA FREE
        SUB #4
        LML OA
        STA M+
        JMP NEXT2
        LOOSE
CONSR9: CALL FINDCELL,CONSR1
        PLACE
I_LAMBDA:                       ; LAMBDA: V = a closure with X = (parameters . body), and the variables ENV
        CALL LAMBDA,NEXT
        PLACE
I_SETB: LDA M+                  ; SETB cell,n: a cell that is one byte = n
        STA OA
        OPND 2
        LML OA
        STA M+
        JMP NEXT2

; ============================================================
;  The instructions: going somewhere else
; ============================================================
        PLACE
I_GO:   LDA M+                  ; GO a: carry on at a, in this page
        STA IPL
        JMP NEXT
        PLACE
I_DO:   ROOM2 DO9               ; DO a: carry on at a, anywhere, and BACK comes back to here. What goes on the stack is the
        LDA IPL                 ;   address of the byte after this instruction, which is I_CAME
        ADD #3
        ONTOA
        LDA IPH
        ONTOA
        JMP I_GOFAR
        LOOSE
DO9:    CALL NEWPAGE,I_DO
        PLACE
I_GOFAR:                        ; GOFAR a: carry on at a, anywhere
        OPND 1
        STA N
        OPND 2
        STA IPH
        LDA N
        STA IPL
        JMP NEXT
        PLACE
I_CAME: STA IPL                 ; BACK has come here from the stack, where the address of this byte was. A = its low half,
        BYTE SPL,1              ;   and the high half is still there, over SP
        STA IPH
        JMP NEXT
        PLACE
I_BACK: JMP BACK                ; BACK: to whoever waits: see WAIT
        PLACE
I_EVAL: JMP EVAL                ; EVAL: go and work E out, and BACK from there
        PLACE
I_PROGN:                        ; PROGN: go and work out the forms in the list X
        LDA X+1
        JZ  RETNIL
        JMP PROGN1
        PLACE
I_IFNIL:                        ; IFNIL r,a: go to a if r is nil
        LML M+
        LMH #$FE
        INM
        LDA M+
        JZ  TAKE2
        JMP NEXT2
        PLACE
I_IFNN: LML M+                  ; IFNN r,a: go to a if r is not nil
        LMH #$FE
        INM
        LDA M+
        JNZ TAKE2
        JMP NEXT2
        PLACE
I_IFMARK:                       ; IFMARK r,a: go to a if r is the mark, or what stands for no value
        LML M+
        LMH #$FE
        INM
        LDA M+
        XOR #>MARKV
        JZ  TAKE2
        JMP NEXT2
        PLACE
I_IFCONS:                       ; IFCONS r,a: go to a if r is a cons
        LDA M+
        STA OB
        CALL TYPEOF
        JZ  TAKE2
        JMP NEXT2
        PLACE
I_IFATOM:                       ; IFATOM r,a: go to a if r is anything else
        LDA M+
        STA OB
        CALL TYPEOF
        JNZ TAKE2
        JMP NEXT2
        PLACE
I_TYPE: LDA M+                  ; TYPE r: CH = what kind of thing r is, as TYPEOF says it
        STA OB
        CALL TYPEOF
        STA CH
        JMP NEXT1
        PLACE
I_IFCH: LDA M+                  ; IFCH n,a: go to a if CH is n
        XOR CH
        JZ  TAKE2
        JMP NEXT2
        PLACE
I_SAME: OPS2                    ; SAME r,s: are they the very same thing? IFY and IFN look at the answer
        LML OA
        LDA M+
        LML OB
        XOR M+
        JNZ SAME1
        LML OA
        INM
        LDA M+
        LML OB
        INM
        XOR M+
SAME1:  STA FLAG
        JMP NEXT2
        PLACE
I_IFY:  LDA FLAG                ; IFY a: go to a if the last test said yes
        JZ  TAKE1
        JMP NEXT1
        PLACE
I_IFN:  LDA FLAG                ; IFN a: go to a if it said no
        JNZ TAKE1
        JMP NEXT1
        PLACE
I_IFLOAD:                       ; IFLOAD a: go to a if the text is not coming from the keyboard
        LDA MODE
        JNZ TAKE1
        JMP NEXT1

; ============================================================
;  Cells: handing them out, and finding the ones that are no longer used
;
;  There is no list of the free cells. Bit 0 of a cell's first byte says that it is free. FREE goes up through memory, a cell at
;  a time, and hands out those that have it: putting a value there takes it off. When it comes to the end, GC finds every cell
;  that can still be reached, and marks all the others as free. Then FREE starts again from the bottom.
;  The last page of cells, 64 of them, is kept back for the prompt: what is typed there is read into them. So when a program has
;  filled every other cell, there is still room to type something that lets go of them.
; ============================================================
; ---- FINDCELL: NEWCELL comes here when FREE is not at a free cell. Now it will be.
        LOOSE
FINDCELL:
        LDM GONE
        IF STRESS
        STI #1                  ; (the build for testing: collect before every single cell)
        CALL GC
        ELSE
        STI #0
        ENDIF
FIND_0: LDA FREE
        JNZ FIND_2
FIND_1: INC FREE+1              ; a page is done
        XOR SCANEND
        JZ  FIND_5
FIND_2: FIRST FREE
        SHR A
        JC  FIND_4
        LDA #4                  ; it is in use
        ADDS FREE
        JNZ FIND_2
        JMP FIND_1
        LOOSE
FIND_4: RET FINDCELL
        LOOSE
FIND_5: DEC FREE+1              ; (so that whoever comes next ends here again)
        LDA GONE
        JNZ FIND_6
        CALL GC
        LDM GONE
        STI #1
        JMP FIND_0
        LOOSE
FIND_6: LDA PROMPT              ; the collector was here a moment ago, and there is none. Is it the prompt that asks?
        JZ  E_CELLS
        LDA SCANEND
        XOR #>HEAPEND
        JZ  E_CELLS
        LDA #>HEAPEND           ;   then on into the last page
        STA SCANEND
        JMP FIND_1
        PLACE
I_UNPROMPT:                     ; UNPROMPT: the prompt has read what was typed. From here on it is a program that asks
        LDM PROMPT              ;   for cells: if FREE is in the last page, it goes to the end of the others
        STI #0
        LDA SCANEND
        XOR #>HEAPEND
        JNZ NEXT
        LDA #>HEAPEND-1
        STA SCANEND
        LDM FREE
        STI #0
        STI #>HEAPEND-512       ; (the page before that one. 0 is "done with it": see FIND_1)
        JMP NEXT

; ---- GC: the collector. It marks every cell that can still be reached: from the registers, from the long stack, and
;      from every symbol's value. Not all of what it finds there is a value, or still means something. MRANGE passes over what
;      can be no cell. And what can be one does no harm: every cell always holds a whole cons, number, closure or macro, or nothing at all.
        LOOSE
GC:     LDA V                   ; the registers that it needs itself are put into cells
        STA KEPT
        LDA V+1
        STA KEPT+1
        LDA E
        STA KEPT+2
        LDA E+1
        STA KEPT+3
        LDA X
        STA KEPT+4
        LDA X+1
        STA KEPT+5
        LDA ENV
        STA KEPT+6
        LDA ENV+1
        STA KEPT+7
        LDA T
        STA KEPT+8
        LDA T+1
        STA KEPT+9
        LDA N
        STA KEPT+10
        LDA M
        STA KEPT+11
; While it works, bit 0 is its mark: this cell can be reached. So first the free cells that are left, from FREE on, lose
; theirs. (All the others have none: they were handed out.)
GC1:    LDA FREE
        JNZ GC2
        INC FREE+1
        XOR #>HEAPEND
        JZ  GC4
GC2:    FIRST FREE
        SHR A
        JNC GC3
        LDA FREE+
        LMP
        DEC M+
GC3:    LDA #4
        ADDS FREE
        JMP GC1
        LOOSE
GC4:    LDM FREE
        STI #0
        STI #>HEAP-1            ; (0 is "that page is done": the next is the first)
        LDA #>HEAPEND-1
        STA SCANEND
        LDM STEP
        STI #2
        LDM RA                  ; V to T, as they lie there
        STI #KEPT
        STI #$FE
        LDM RZ
        STI #KEPT+10
        STI #$FE
        CALL MRANGE
        LDM RA                  ; F, Y, Z and W, in their own cells
        STI #F
        STI #$FE
        LDM RZ
        STI #KNIL
        STI #$FE
        CALL MRANGE
        LDM RA                  ; the stack
        STI #<STACK
        STI #>STACK
        COPY RZ,SPL
        CALL MRANGE
        LDM RA                  ; the symbols: the second half of each
        STI #<SYMS+2
        STI #>SYMS
        LDA SYMEND
        ADD #2
        STA RZ
        LDA SYMEND+1
        STA RZ+1
        LDM STEP
        STI #4
        CALL MRANGE
; Now bit 0 is on in every cell that is in use, and off in all the others. It is turned over, in all of them: so it says that
; a cell is free.
        LDM RA
        STI #0
        STI #>HEAP
GC5:    LDA RA+                 ; eight cells at a time
        LMP
        FLIP
        FLIP
        FLIP
        FLIP
        FLIP
        FLIP
        FLIP
        FLIP
        LDA #32
        ADDS RA
        JNZ GC5
        INC RA+1
        XOR #>HEAPEND
        JNZ GC5
        LDA KEPT
        STA V
        LDA KEPT+1
        STA V+1
        LDA KEPT+2
        STA E
        LDA KEPT+3
        STA E+1
        LDA KEPT+4
        STA X
        LDA KEPT+5
        STA X+1
        LDA KEPT+6
        STA ENV
        LDA KEPT+7
        STA ENV+1
        LDA KEPT+8
        STA T
        LDA KEPT+9
        STA T+1
        LDA KEPT+10
        STA N
        LDA KEPT+11
        STA M
        RET GC
; ---- MRANGE: mark from every pointer that lies from RA up to RZ, STEP bytes apart.
        LOOSE
MRANGE: LDA RA
        XOR RZ
        JNZ MRANGE1
        LDA RA+1
        XOR RZ+1
        JZ  MRANGE9
MRANGE1:
        HALF1 C,RA
        SUB #>HEAP              ; (A is C+1) below the cells: a symbol, and its value is marked from the symbols
        JC  MRANGE2
        SUB #HEAPN
        JNC MRANGE2             ; past them: no value at all
        LDA C
        AND #3
        JNZ MRANGE2             ; no cell starts there
        CALL MARK
MRANGE2:
        LDA STEP
        ADDS RA
        JNC MRANGE
        INC RA+1
        JMP MRANGE
        LOOSE
MRANGE9:
        RET MRANGE

        LOOSE
MUP2:   HALF1 N,P               ; P's first half is the way back, and that half is done. N, M = the way back, bit 0 and all
        LDA P+1
        LML P,#>SCR
        STA M+
        STA M+
        LDA C                   ; the first half is put right, with the mark in it
        ADD #1
        LML P,#>SCR
        LMH M+
        STA M+
        INC P
        LDA C+1
        LML P,#>SCR
        LMH M+
        STA M+
        LDA T+1                 ; is there anything to do down the second half?
        SUB #>HEAP
        JC  MUP3
        FIRST T
        SHR A
        JC  MUP3
        INC P                   ; the way back moves there,
        LDA P+1
        LML P,#>SCR
        STA M+
        STA M+
        LDA N
        LML P,#>SCR
        LMH M+
        STA M+
        INC P
        LDA M
        LML P,#>SCR
        LMH M+
        STA M+
        LDA #-3
        ADDS P
        COPY C,T                ;   and down that we go
        JMP MDOWN
        LOOSE
MUP3:   LDA P                   ; no: P is done too, and we go back up
        SUB #1
        STA C
        LDA P+1
        STA C+1
        LDA N
        SUB #1
        STA P
        LDA M
        STA P+1
        JMP MUP
; ============================================================
;  The instructions: symbols
; ============================================================
; ---- ISNAME: the register OB must hold a symbol that can be given a value: not nil.
        LOOSE
ISNAME: CALL TYPEOF
        XOR #1
        JNZ ISNAME1
        LML OB
        INM
        LDA M+
        JZ  ISNAME1
        RET ISNAME
        LOOSE
ISNAME1:
        LDM OA
        STI #V
        CALL MOVE
        LDA #<M_NAME
        JMP ERRV
; ---- OWN: the symbol in the register OB has been given a value by the person: save will
;      write it. (The library's own names are given theirs while MODE is 2.)
        LOOSE
OWN:    LDA MODE
        XOR #2
        JZ  OWN9
        LML OB
        LDA M+
        LMP
        LDA #OWNED
        ORS M+
OWN9:   RET OWN
        PLACE
I_SETVAL:                       ; SETVAL: the symbol X gets the value V, in its own cell
        LDM OB
        STI #X
        CALL ISNAME
        REGS X,V
        LDA #2
        CALL STORE
        LDM OB
        STI #X
        CALL OWN,NEXT
        PLACE
I_NOTOWN:                       ; NOTOWN a: go to a unless the symbol W has the mark that OWN gives
        LDA W
        INM
        LMPA
        AND #OWNED
        JZ  TAKE1
        JMP NEXT1
        PLACE
I_ISSYM:                        ; ISSYM r: r must be a symbol, nil too
        LDA M+
        STA OB
        CALL TYPEOF
        XOR #1
        JNZ ISNAME1
        JMP NEXT1

; ============================================================
;  The instructions: reading
; ============================================================
; ---- GETB: CH = A = the byte at SRC, and SRC moves on.
        LOOSE
GETB:   LDA SRC
        INM
        LMPA
        STA CH
        INC SRC
        JNZ GETB1
        INC SRC+1
GETB1:  LDA CH
        RET GETB
; ---- GETCH: CH = A = the next character of the text. A typed line ends with a CR and a 0:
;      at the 0 the next line is asked for. A file or the library ends with a 0, and then
;      the keyboard is listened to again.
        LOOSE
GETCH:  LDA SRC+1               ; is a sector of the file being loaded used up?
        XOR #>SDEND
        JNZ GETCH1
        CALL SECTOR
GETCH1: CALL GETB
        JZ  GETCH2
        RET GETCH
        LOOSE
GETCH2: LDA MODE
        JNZ EOF
        CALL RDLINE,GETCH
        LOOSE
SECTOR: INC C4                  ; the next sector of the file
        LDA #0
        CALL SDIO
        LDM SRC
        STI #<SDBUF
        STI #>SDBUF
        RET SECTOR
        LOOSE
EOF:    LDA MODE
        XOR #2
        LDM MODE                ; (A is left alone)
        STI #0
        JZ  START7              ; that was the library: the start is nearly over
        JMP QUIET
; ---- an error. A = which message. ERRV: V is the thing that was wrong, and is shown first.
;      Everything on the stack is forgotten, and so is the rest of the line or the file.
        LOOSE
E_DEEP: LDA #<M_DEEP
        JMP ERR0
        LOOSE
E_CELLS:
        LDA #<M_CELLS
        JMP ERR0
        LOOSE
E_DIV0: LDA #<M_DIV0
        JMP ERR0
        LOOSE
E_BREAK:
        LDA #<M_BREAK
        JMP ERR0
        LOOSE
E_NAMES:
        LDA #<M_NAMES
        JMP ERR0
        LOOSE
E_LONG: LDA #<M_LONG
ERR0:   STA EMSG
        LDA SDFLD               ; at the start the card is only looked for: nobody has asked, so nothing is wrong (see start.asm)
        XOR #F_TXT
        JZ  STNONE
        LDM FLAG
        STI #1
        NILTO V                 ; (V lets go too: it may be all that holds on to a mountain of cells)
        JMP ERR1
        LOOSE
ERRV:   STA EMSG
        LDM FLAG
        STI #0
ERR1:   LDM MODE
        STI #0
        LDM IPL
        STI #<ERRPT-1
        STI #>ERRPT-1
        JMP QUIET1
        LOOSE
QUIET:  LDM IPL                 ; back to the prompt, with nothing left to read
        STI #<REPL-1
        STI #>REPL-1
QUIET1: LDM SRC
        STI #<LBUF+255          ; (the last byte of the line's page, which is always 0)
        STI #>LBUF
QUIET2: LDM E                   ; the registers let go of what they held: E, X and ENV,
        LDA #3
QUIET3: STI #<NIL
        STI #>NIL
        SUB #1
        JNZ QUIET3
        NILTO T
        LDM F                   ;   and F to W
        LDA #4
QUIET4: STI #<NIL
        STI #>NIL
        SUB #1
        JNZ QUIET4
        LDM SPL                 ;   both stacks are empty,
        STI #<STACK
        STI #>STACK
        LDM HP
        STI #WAIT1
        LDM DEPTH
        STI #0
        LDM OUTM                ;   and what is printed goes to the screen
        STI #0
        STI #0                  ; (IND)
        JMP NEXT

        PLACE
I_SKIPWS:                       ; SKIPWS: CH = the next character that is not a space, a line end
        CALL GETCH              ;   or a comment: a comment runs from ; to the end of its line
        SUB #33
        JC  I_SKIPWS
        XOR #26                 ; (59, the semicolon, less 33)
        JNZ NEXT
SKIP1:  CALL GETCH
        XOR #13
        JZ  I_SKIPWS
        XOR #7                  ; (13 XOR 10)
        JZ  I_SKIPWS
        JMP SKIP1
; ---- TOKEN: TBUF = the name that starts with CH: up to a space, a bracket or the end of the line, none of which is
;      taken. A string runs from its quote mark to the next one, which is taken and dropped
        PLACE
I_TOKEN:
        JMP TOKEN
        LOOSE
TOKEN:  LDM D
        STI #1
        LDA CH
        XOR #'"'
        STA QM                  ; QM = 0 for a string
        LDM HV
        STI #0
TOKEN1: LDA CH
        LML D,#>TBUF
        STA M+
        ADDS HV                 ; (the sum of the characters: SYMBOL wants it)
        INC D
        JZ  E_LONG
        LDA QM
        JZ  TOKEN3
        LDA SRC+1               ; (as GETCH does)
        XOR #>SDEND
        JNZ TOKEN2
        CALL SECTOR
TOKEN2: LDA SRC                 ; a look at the next character
        INM
        LMPA
        SUB #33
        JC  TOKEN9
        SUB #7                  ; (
        JZ  TOKEN9
        SUB #1                  ; )
        JZ  TOKEN9
        CALL GETB,TOKEN1
        LOOSE
TOKEN3: CALL GETCH
        XOR #'"'
        JNZ TOKEN1
TOKEN9: LDA D
        SUB #1
        LML #0,#>TBUF
        STA M+                  ; its length
        JMP NEXT
; ---- NUMBER: is TBUF a number: digits, with or without a minus in front? Then V is that number
        PLACE
I_NUMBER:
        JMP NUMBER
        LOOSE
NUMBER: LML #0,#>TBUF
        LDA M+
        STA CNT
        LML #1,#>TBUF
        LDA M+
        XOR #'-'
        STA SGN                 ; SGN = 0 with a minus
        LDM D
        STI #1
        JNZ NUMB1               ; (A is still what the XOR left)
        LDA CNT
        SUB #1
        JZ  NUMB9               ; a minus and nothing else is a name
        LDM D
        STI #2
NUMB1:  LDM N
        STI #0
        STI #0
NUMB2:  LML D,#>TBUF
        LDA M+
        SUB #'0'
        STA CH
        SUB #10
        JNC NUMB9               ; no digit
        LDA N                   ; N, M = 10 times themselves and the digit: twice, kept in T, then 8 times, and the two added
        ADDS N
        STA T
        LDA M
        ADC A
        STA M
        STA T+1
        LDA N
        ADDS N
        LDA M
        ADC A
        STA M
        LDA N
        ADDS N
        LDA M
        ADC A
        STA M
        LDA T
        ADDS N
        LDA T+1
        ADC M
        STA M
        LDA CH
        ADDS N
        JNC NUMB3
        INC M
NUMB3:  LDA D
        XOR CNT
        JZ  NUMB4
        INC D
        JMP NUMB2
        LOOSE
NUMB4:  LDA SGN
        JNZ NUMB5
        CALL NEGN
NUMB5:  CALL NEWNUM
        LDM FLAG
        STI #0
        JMP NEXT
        LOOSE
NUMB9:  LDM FLAG
        STI #1
        JMP NEXT

; ---- Finding a symbol by its name, and a name by its symbol.
;      The names stand in a row, as long as each is. NAMELO and NAMEHI hold where the name of every fourth symbol is: that of
;      the symbols whose address ends in a hex 0. From there it is at most three names on: BANK says how many.
;      A symbol's address is $hln, and its number in these pages, and in LINKS, is $lh: that is what one AND and one OR make
;      of it. n is 0, 4, 8 or 12, and BANK is 0, 1, 2 or 3 for it.
;      To find a symbol, the characters of its name are added up. The sum's lowest six bits are one of 64 chains, and each
;      bank has 64 of its own: HEADS has the number of the first symbol in each, LINKS that of the one after it, and 0 is the
;      end. (No symbol has the number 0.) So of all the symbols only one or two are looked at.
; ---- SYMBOL: V = the symbol whose name is in TBUF, and the sum of its characters in HV
        PLACE
I_SYMBOL:
        JMP SYMBOL
        LOOSE
SYMBOL: LDM BANK
        STI #0
        LDA HV
        AND #63
        STA HV
SYMB1:  LML HV,#>HEADS
        LDA M+
        JZ  SYMB7               ; nothing in this chain
SYMB2:  STA Q
        CALL NAMEOF
        LML #0,#>TBUF
        XOR M+
        JNZ SYMB6               ; another length
        LML #0,#>TBUF
        LDA M+
        STA D
SYMB3:  INC T                   ; the characters. (T's page is only stepped when T comes to 0)
        JNZ SYMB4
        INC T+1
SYMB4:  FIRST T
        STA CNT
        INC Q+1                 ; Q+1 counts up along TBUF
        LML Q+1,#>TBUF
        LDA M+
        XOR CNT
        JNZ SYMB6
        DEC D
        JNZ SYMB3
        LDA BANK                ; it is this one. V = its address
        ADD A
        ADD A
        STA V
        LDA Q
        AND #$F0
        ORS V
        LDA Q
        AND #$0F
        STA V+1
        JMP NEXT
        LOOSE
SYMB6:  LDA BANK                ; the next in the chain
        ADD #>LINKS
        LML Q
        LMH A
        LDA M+
        JNZ SYMB2
SYMB7:  LDA #64                 ; the next bank's chain
        ADDS HV
        INC BANK
        XOR #4
        JNZ SYMB1
        CALL NEWSYM,NEXT
; ---- NAMEOF: T = where the name of the symbol with the number Q in the bank BANK is, and A = its length. (Q+1 = 0, for SYMBOL)
        LOOSE
NAMEOF: LML Q,#>NAMELO
        LDA M+
        STA T
        LML Q,#>NAMEHI
        LDA M+
        STA T+1
        LDA BANK
        JZ  NAMEOF3
NAMEOF1:
        STA CNT
        FIRST T                 ; past one name
        ADD #1
        ADDS T
        JNC NAMEOF2
        INC T+1
NAMEOF2:
        LDA CNT
        SUB #1
        JNZ NAMEOF1
NAMEOF3:
        STA Q+1
        FIRST T
        RET NAMEOF
; ---- NEWSYM: V = a new symbol, whose name is in TBUF. HV = the sum of its characters, or just the lowest six bits.
        LOOSE
NEWSYM: COPY V,SYMEND           ; is there room for its cell, and for its name?
        LDA V
        XOR #<SYMLAST
        JNZ NEWSYM1
        LDA V+1
        XOR #>SYMLAST
        JZ  E_NAMES
NEWSYM1:
        COPY T,NAMEND
        XOR #>CORE-1            ; (A is still T+1)
        JZ  E_NAMES
        LDA V                   ; its number, and its bank
        AND #$F0
        OR  V+1
        STA Q
        LDA V
        SHR A
        SHR A
        AND #3
        STA BANK
        JNZ NEWSYM2
        LDA T                   ; the first of four: where its name is
        LML Q,#>NAMELO
        STA M+
        LDA T+1
        LML Q,#>NAMEHI
        STA M+
NEWSYM2:
        LDA HV                  ; it becomes the first of its chain
        AND #63
        STA HV
        LDA V                   ;   (the bank times 64: its address's lowest digit times 16)
        ADD A
        ADD A
        ADD A
        ADD A
        ADDS HV
        LML HV,#>HEADS
        LDA M+
        STA CNT
        LDA Q
        LML HV,#>HEADS
        STA M+
        LDA BANK                ;   and the one that was the first comes after it
        ADD #>LINKS
        LML Q,#>SCR
        STA M+
        LDA CNT
        LML Q,#>SCR
        LMH M+
        STA M+
        LML #0,#>TBUF           ; its name
        LDA M+
        STA CNT
        LDM D
        STI #0
NEWSYM3:
        LDA T+1                 ; TBUF's bytes go to T, one at a time (through a pointer: see the top)
        LML T,#>SCR
        STA M+
        LML D,#>TBUF
        LDA M+
        LML T,#>SCR
        LMH M+
        STA M+
        INC T
        JNZ NEWSYM4
        INC T+1
NEWSYM4:
        LDA D
        XOR CNT
        JZ  NEWSYM5
        INC D
        JMP NEWSYM3
        LOOSE
NEWSYM5:
        COPY NAMEND,T
        LDA V+                  ; its cell: no code, and no value yet
        LMP
        STI #SYMBOL_
        STI #@NOTFN
        STI #<UNBOUND
        STI #>UNBOUND
        LML #1,#>TBUF
        LDA M+
        XOR #'"'
        JNZ NEWSYM6
        REGS V,V                ; a string: its value is itself
        LDA #2
        CALL STORE
NEWSYM6:
        LDA #4
        ADDS SYMEND
        JNC NEWSYM7
        INC SYMEND+1
NEWSYM7:
        RET NEWSYM
        PLACE
I_ADDB: LDA M+                  ; ADDB cell,n: a one-byte cell = itself + n
        STA OA
        OPND 2
        LML OA
        ADDS M+
        JMP NEXT2

; ============================================================
;  The instructions: printing
; ============================================================
; ---- FINDNM: T = where the name of the symbol X is, and CNT = its length. See SYMBOL.
        LOOSE
FINDNM: LDA X
        AND #$F0
        OR  X+1
        STA Q
        LDA X
        SHR A
        SHR A
        AND #3
        STA BANK
        CALL NAMEOF
        STA CNT
        RET FINDNM
        PLACE
I_PRATOM:                       ; PRATOM: print X, which is a symbol or a number
        FIRST X
        XOR #NUMBER_
        JZ  PRNUM
        CALL FINDNM
        LDM QM
        STI #0
PRAT4:  INC T
        JNZ PRAT5
        INC T+1
PRAT5:  FIRST T
        STA N
        XOR #'"'
        JNZ PRAT6
        LDA QF                  ; a string's quote mark: print shows it, and princ does not
        STA QM
        JZ  PRAT7
PRAT6:  LDA N
        CALL EMIT
PRAT7:  DEC CNT
        JNZ PRAT4
        LDA QM
        JZ  NEXT
        LDA #'"'                ; and the one that closes it
        CALL EMIT,NEXT
        LOOSE
PRNUM:  HALF2 N,X
        CALL PNUM,NEXT
        PLACE
I_PRFN: LDM OB                  ; PRFN: X is a closure or a macro. Print (closure or (macro, and
        STI #X                  ;   X = its inside
        CALL TYPEOF
        XOR #6
        JNZ PRFN1
        LDA #<M_CLO
        JMP PRFN2
        LOOSE
PRFN1:  LDA #<M_MAC
PRFN2:  CALL PSTR
        REST X
        JMP NEXT
        PLACE
I_SAY:  LDA M+                  ; SAY c: send the character c. (And Ctrl-C is looked for: a list
        CALL EMIT               ;   that goes round in a ring is printed for ever)
        LDA LSR
        AND #1
        JZ  NEXT1
        CALL POLL,NEXT1
        PLACE
I_NEWLINE:                      ; NEWLINE: CR and LF
        CALL CRLF,NEXT
        PLACE
I_FRESH:                        ; FRESH: a new line, unless the cursor is at the left edge already
        LDA COL
        JZ  NEXT
        CALL CRLF,NEXT
        PLACE
I_PRMSG:                        ; PRMSG: the message of the error that happened, and a new line
        LDM MP
        STI #>ERRS
        LDA EMSG
        CALL PSTR/PSTR0
        CALL CRLF,NEXT
        PLACE
I_ERRV: LDA M+                  ; ERRV m: the error with message m, about the thing in V
        JMP ERRV
        PLACE
I_ERR:  LDA M+                  ; ERR m: the error with message m, and no thing
        JMP ERR0

; ---- PNUM: print N and M as a number with a sign.
        LOOSE
PNUM:   LDA M
        JNN PNUM1
        LDA #'-'
        CALL EMIT
        CALL NEGN
PNUM1:  LDM T
        STI #10
        STI #0
        LDM BP
        STI #BUFEND
PNUM2:  CALL UDIV               ; peel off the last digit
        DEC BP
        LDA V
        ADD #'0'
        LML BP
        STA M+
        LDA N
        OR  M
        JNZ PNUM2
PNUM3:  LML BP                  ; send them, first digit first
        LDA M+
        CALL EMIT
        INC BP
        XOR #BUFEND
        JNZ PNUM3
        RET PNUM

; ============================================================
;  The instructions: the pretty printer
; ============================================================
        PLACE
I_MEASURE:                      ; MEASURE: from now on what is printed is only counted
        LDA OUTM
        STA OUTS
        LDM OUTM
        STI #2
        LDM MCNT
        STI #0
        JMP NEXT
        PLACE
I_FITS: LDA OUTS                ; FITS a: printing again. Go to a if what was counted fits on this line
        STA OUTM
        LDA COL
        ADD MCNT
        JC  NEXT1
        SUB #WIDTH
        JC  TAKE1
        JMP NEXT1
        PLACE
I_SPACES:                       ; SPACES: a new line, and IND spaces
        CALL CRLF
        LDA IND
        JZ  NEXT
        STA CNT
SPACES1:
        LDA #' '
        CALL EMIT
        DEC CNT
        JNZ SPACES1
        JMP NEXT
; ---- STEPW: W, a symbol, becomes the symbol after it
        PLACE
I_STEPW:
        JMP STEPW
        LOOSE
STEPW:  LDA #4
        ADDS W
        JNC NEXT
        INC W+1
        JMP NEXT

; ============================================================
;  Files on the SD card
;  sd.asm, which BASIC and B8Script use too, starts the card and reads and writes sectors.
;  A file is its text and a 0. docs/sd-card.md has the layout of a card.
; ============================================================
        LOOSE
SDNC:   LDA #<M_NOCARD          ; what the card's routines find wrong: nothing answers,
        JMP ERR0
        LOOSE
SDOLD:                          ;   an old card that counts in bytes, or one that answers wrongly,
SDFAIL: LDA #<M_CARD
        JMP ERR0
        LOOSE
SDNOT:  LDA #<M_NOTOURS         ;   or one that is not formatted as ours
        JMP ERR0
        LOOSE
E_FULL: LDA #<M_FULL            ; the card's directory is full: 255 files
        JMP ERR0
        LOOSE
E_NOFILE:
        COPY V,X                ; no file of that name
        LDA #<M_NOFILE
        JMP ERRV

; ---- NAMEIN: V is a symbol or a string, and names a file. Nothing waits on the short stack any more, and X = V. The name's
;      characters go into TBUF from the second byte: small letters as capitals, .LSP after it if it has no dot, 12
;      characters at most, and a 0. Then the card is started and the file looked for: A = 0 if it is there.
        LOOSE
NAMEIN: CALL ALONEV
        LDM OB
        STI #X
        CALL ISNAME
        CALL FINDNM             ; T = where its name is, and CNT = how long
        LDM D
        STI #1
        LDM QM                  ; QM: it has a dot
        STI #0
NAMEIN1:
        INC T
        JNZ NAMEIN2
        INC T+1
NAMEIN2:
        FIRST T
        STA N
        XOR #'"'
        JZ  NAMEIN5             ; a string's quote mark is no part of the name
        XOR #12                 ; (the quote mark XOR the dot)
        JNZ NAMEIN3
        LDM QM
        STI #1
NAMEIN3:
        LDA N
        SUB #'a'
        SUB #26
        JNC NAMEIN4
        LDA #-32                ; a small letter
        ADDS N
NAMEIN4:
        LDA N
        LML D,#>TBUF
        STA M+
        INC D
NAMEIN5:
        DEC CNT
        JNZ NAMEIN1
        LDA QM
        LML D,#>TBUF
        JNZ NAMEIN6
        TEXT ".LSP"
NAMEIN6:
        STI #0
        LML #13,#>TBUF
        STI #0
        CALL SDMNT
        LDM SDNB
        STI #1
        CALL SDFND
        RET NAMEIN

        PLACE
FILES:  LDA X+1                 ; (files): the names of the files in Lisp's folder, five on a line
        JNZ E_ARGS
        CALL SDMNT
FILES1: LML DOFF,#>SDBUF
        LDA M+
        JZ  FILES4      ; an entry that starts with a 0 is free
        LDA DOFF                ; its name is the text at the entry's start
        STA D
FILES2: LML D,#>SDBUF
        LDA M+
        JZ  FILES3
        CALL EMIT
        INC D
        JMP FILES2
        LOOSE
FILES3: LDA COL                 ; was that the fifth of the line, which starts at column 64?
        SUB #64
        JNC FILES6
FILES5: LDA #' '                ; no: spaces, until the column is a multiple of 16
        CALL EMIT
        LDA COL
        AND #15
        JNZ FILES5
        JMP FILES4
        LOOSE
FILES6: CALL CRLF
FILES4: CALL SDNXT
        JNZ FILES1
        LDA COL                 ; the last line is not full: end it
        JZ  FALSE
        CALL CRLF,FALSE
        PLACE
DELETE: CALL NAMEIN             ; (delete "NAME"): the file is taken off the card: its entry's
        JNZ E_NOFILE            ;   first byte becomes 0, and the entry is free
        LML DOFF,#>SDBUF
        STI #0
        LDA #7
        CALL SDDIO,TRUE
        PLACE
LOADF:  CALL NAMEIN             ; (load "NAME"): the text comes from that file, until its 0. It is read at the prompt,
        JNZ E_NOFILE            ;   as the keyboard is: whatever was running is over
        LDA SLOT                ; a file's sector: the entry's number, and then which of its own
        STA C3
        LDM C4
        STI #$FF                ; (the first to be fetched is the one after this: 0)
        LDM SRC
        STI #<SDEND             ; (nothing of a sector is left to take)
        STI #>SDEND
        LDM MODE
        STI #1
        LDM IPL
        STI #<REPL-1
        STI #>REPL-1
        JMP QUIET2
        PLACE
I_SAVEOPEN:                     ; SAVEOPEN: from now on what is printed goes to the file that V names:
        CALL NAMEIN             ;   the one of that name, or else the first entry that is free
        JZ  SAVEO1
        CALL SDMNT/SDDIR
        LDM SDNB
        STI #13                 ; (the name that is no name: what is found is a free entry)
        CALL SDFND
        JNZ E_FULL
SAVEO1: LDA SLOT
        STA C3
        LDM C4
        STI #0
        LDM OUTP
        STI #<SDBUF
        STI #>SDBUF
        LDM OUTM
        STI #1
        JMP NEXT
; ---- EMIT comes here with each character that goes to the file, in CHO.
        LOOSE
EMITSD: LDA OUTP+1              ; (through a pointer: see the top)
        LML OUTP,#>SCR
        STA M+
        LDA CHO
        LML OUTP,#>SCR
        LMH M+
        STA M+
        INC OUTP
        JNZ EMIT6
        INC OUTP+1
        XOR #>SDEND
        JNZ EMIT6
        LDA #7                  ; the sector is full: it is written, and the next one started
        CALL SDIO
        INC C4
        LDM OUTP
        STI #<SDBUF
        STI #>SDBUF
        RET EMIT
; ---- SAVECLOSE: the file is done. Its last sector is written, and then its entry: the name, and how long the text is.
;      That is 512 for each sector that is full, and how far OUTP is into this one
        PLACE
I_SAVECLOSE:
        JMP SAVEC
        LOOSE
SAVEC:  LDA OUTP
        STA LN
        LDA C4
        ADD A
        ADD OUTP+1
        SUB #>SDBUF
        STA LN+1
        LDA #0                  ; a 0 after the text, which is not counted
        CALL EMIT
        LDA #7
        CALL SDIO
        LDM OUTM
        STI #0
        CALL SDDIO/SDDRD        ; the entry's sector again: SDBUF has held the file since
        LDA DOFF
        STA CNT
        LDM D
        STI #1
SAVEC1: LML D,#>TBUF            ; the name goes at the entry's start, with its 0,
        LDA M+
        LML CNT,#>SDBUF
        STA M+
        JZ  SAVEC2
        INC D
        INC CNT
        JMP SAVEC1
        LOOSE
SAVEC2: LDA DOFF                ;   and the length in its last three bytes
        ADD #13
        STA CNT
        LDA LN
        LML CNT,#>SDBUF
        STA M+
        INC CNT
        LDA LN+1
        LML CNT,#>SDBUF
        STA M+
        STI #0                  ; (the third is always 0: only a story of Zork's is longer)
        LDM COL
        STI #0
        LDA #7
        CALL SDDIO,NEXT

; ============================================================
;  The keyboard and the screen
; ============================================================
        LOOSE
EMIT:   STA CHO                 ; send the character in A
        LDA OUTM
        XOR #2
        JZ  EMIT5               ; (the pretty printer is only measuring)
        LDA CHO                 ; count the column
        SUB #13
        JNZ EMIT1
        STA COL                 ; CR: the left edge
        JMP EMIT3
        LOOSE
EMIT1:  ADD #3
        JZ  EMIT3               ; LF does not move it
        INC COL
EMIT3:  LDA OUTM
        JNZ EMITSD              ; save is listing: it goes to the card
EMIT0:  LDA LSR
        AND #$20
        JZ  EMIT0
        LDA CHO
        STA RBR                 ; (always store to the UART by naming its cell)
        RET EMIT
        LOOSE
EMIT5:  LDA MCNT
        ADD #1
        JZ  EMIT6               ; (255 stays 255)
        STA MCNT
EMIT6:  RET EMIT
        LOOSE
CRLF:   LDA #13
        CALL EMIT
        LDA #10
        CALL EMIT
        RET CRLF
        LOOSE
PSTR:   LDM MP                  ; send the message that starts at byte A of the messages' page.
        STI #>MSGS              ;   (CALL PSTR/PSTR0: of the page MP)
PSTR0:  STA MS
PSTR1:  LDA MP
        LML MS
        LMH A
        LDA M+
        JZ  PSTR2
        CALL EMIT
        INC MS
        JMP PSTR1
        LOOSE
PSTR2:  RET PSTR

; ---- POLL: has a key come? Ctrl-C stops what is running. Any other key is kept for later.
        LOOSE
POLL:   LDA MODE                ; (not while the library is read at power-on: a key then waits in the UART)
        XOR #2
        JZ  POLL9
        LDA LSR
        AND #$01
        JZ  POLL9
        LDA KTAIL
        ADD #1
        XOR KHEAD
        JZ  POLL9               ; no room: it waits in the UART, which tells the terminal to stop
        LDA RBR
        STA CHO
        XOR #3
        JZ  E_BREAK
        LDA CHO
        LML KTAIL,#>KBUF
        STA M+
        INC KTAIL
POLL9:  RET POLL
; ---- GETKEY: A = the next key, or 0 if there is none. It does not wait.
        LOOSE
GETKEY: LDA KHEAD
        XOR KTAIL
        JZ  GETKEY1
        LML KHEAD,#>KBUF
        LDA M+
        STA CHO
        INC KHEAD
        LDA CHO
        RET GETKEY
        LOOSE
GETKEY1:
        LDA LSR
        AND #$01
        JZ  GETKEY2
        LDA RBR
GETKEY2:
        RET GETKEY
; ---- RDLINE: a line from the keyboard into LBUF, shown as it is typed, and SRC at its start.
;      The prompt is > and a space, with the number of brackets still open in front, if any are.
        LOOSE
RDLINE: LDA DEPTH
        JZ  RDL00
        STA N
        LDM M
        STI #0
        CALL PNUM
        JMP RDL0
        LOOSE
RDL00:  LDA PROMPT
        JZ  RDL01               ; (a program is reading: it says for itself what it wants)
RDL0:   LDA #<M_PROMPT
        CALL PSTR
RDL01:  LDM LI
        STI #0
KEY:                            ; (tools/harness_lisp.py watches this address: Lisp is waiting)
RDL1:   INC RN                  ; (count the wait: random starts from it)
        CALL GETKEY
        JZ  RDL1
        STA CH
        SUB #3
        JZ  E_BREAK
        SUB #5
        JZ  RDLBS               ; Backspace
        SUB #2
        JZ  RDLLF               ; Line feed
        SUB #3
        JZ  RDLCR               ; Enter
        SUB #114
        JZ  RDLBS               ; Delete
        LDA CH
        SUB #32
        JC  RDL1                ; any other control character: not taken
        LDA CH
        JN  RDL1
        LDA LI
        SUB #252
        JZ  RDL1                ; full: no more are taken
        LDA CH
        LML LI,#>LBUF
        STA M+
        INC LI
        LDA CH
        CALL EMIT,RDL1
        LOOSE
RDLBS:  LDA LI
        JZ  RDL1
        DEC LI
        LDA #<M_BS              ; rub it out on the screen
        CALL PSTR,RDL1
        LOOSE
RDLLF:  LDA LI                  ; A line feed ends the line as Enter does, for text that is pasted in.
        JZ  RDL1                ;   With nothing typed it does nothing: so the one after a CR is passed over
RDLCR:  LML LI,#>LBUF
        STI #13
        STI #0
        LDM SRC
        STI #<LBUF
        STI #>LBUF
        CALL CRLF
        RET RDLINE

; ============================================================
;  The card itself. It asks for no places, so it is behind them, with all that comes after
; ============================================================
        INCLUDE ../../shared/folders.asm
        MACRO SDFOLDER          ; (LSP, but at the start it is TXT: see start.asm)
        LDA SDFLD
        STA C2
        ENDM
        INCLUDE ../../shared/sd.asm

; ============================================================
;  The page that says how this works, if the card has its text and Esc is the first key. EOF comes here when the library has
;  been read, which takes 0.05 seconds: "VMH11 Lisp" stands there already, and its line is not ended yet.
;  Below is what start.asm asks of this ROM
; ============================================================
F_OWN   = F_LSP
        MACRO STNAME
        LML #0,#>SDNAME
        TEXT "LISP.TXT\0"
        STC SDNB,#0
        ENDM
        MACRO STSEND
        CALL EMIT
        ENDM
        MACRO STKEY
STKEY1: CALL GETKEY
        JZ  STKEY1
        ENDM
        MACRO STTYPE            ; a key that is typed for him goes where the keys wait that came too early
        LML KTAIL,#>KBUF
        STA M+
        INC KTAIL
        ENDM
        MACRO STBACK            ; and the first key goes back in the same way: no other has been put there yet, for nothing has called POLL
        LDA STN
        STTYPE
        ENDM
STAGAIN:
        LDA #<M_HELLO
        CALL PSTR
START7:
        INCLUDE ../../shared/start.asm
STOVER: CALL CRLF,QUIET

; ============================================================
;  Power on
; ============================================================
RESET:  LDA #$83        ; UART: 115,200 baud, 8 bits, no parity. (Always store to the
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

; ROM cannot be read as data, so everything that is not code is stored into RAM here: the
; messages, the core, the ROM's own names and its library.
        AT   MSGS+2
M_HELLO = HERE
        TEXT "VMH11 Lisp\0"      ; (the line is ended at STOVER)
M_PROMPT = HERE
        TEXT "> \0"
M_BS    = HERE
        STI  #8
        STI  #' '
        STI  #8
        STI  #0
M_CLO   = HERE
        TEXT "(closure\0"
M_MAC   = HERE
        TEXT "(macro\0"
        AT   ERRS
M_UNBOUND = HERE
        TEXT " has no value\0"
M_NOTFN = HERE
        TEXT " is not a function\0"
M_NOTLIST = HERE
        TEXT " is not a list\0"
M_NOTNUM = HERE
        TEXT " is not a number\0"
M_NAME  = HERE
        TEXT " is not a name\0"
M_ARGS  = HERE
        TEXT ": wrong number of arguments\0"
M_CELLS = HERE
        TEXT "out of cells\0"
M_DEEP  = HERE
        TEXT "too deep\0"
M_DIV0  = HERE
        TEXT "division by zero\0"
M_BREAK = HERE
        TEXT "stopped\0"
M_PAREN = HERE
        TEXT ") without (\0"
M_NAMES = HERE
        TEXT "too many names\0"
M_LONG  = HERE
        TEXT "name too long\0"
M_NOCARD = HERE
        TEXT "no card\0"
M_CARD  = HERE
        TEXT "card error\0"
M_NOTOURS = HERE
        TEXT "card not formatted\0"
M_FULL  = HERE
        TEXT "card full\0"
M_NOFILE = HERE
        TEXT " not found\0"

        INCLUDE lisp-core.asm

; The tables for the two pages BACKS and SAVES: see WAIT and SPILL. First byte n is n in the one, and SAVE0 in the other: right for
; everything that needs no registers. Then for each of those that do, the places that save them and that bring them back.
        LDM D
        STI #0
BOOT0:  LDA D
        LML D,#>BACKS
        STA M+
        LML D,#>SAVES
        STI #0
        INC D
        JNZ BOOT0
        MACRO NEEDS             ; NEEDS a,XE: a needs what SAVEXE and RESTXE say
        LML #@\1,#>SAVES
        STI #WITH\2
        LML #@\1,#>BACKS
        STI #@REST\2
        ENDM
        NEEDS FN2C,XE
        NEEDS FN2D,X
        NEEDS HEAD7,XE
        NEEDS ARG1,F
        NEEDS ARGN,ALL
        NEEDS ARGLAST,FY
        NEEDS PROGN3,XE
        NEEDS IF2,XE
        NEEDS AND3,XE
        NEEDS OR3,XE
        NEEDS COND3,XE
        NEEDS SETQ2,XE
        NEEDS LET4,XE

; The ROM's own names: for each, what kind of thing it is, the place of its code, and its characters, the last with
; $80 added. BOOT4 below makes a symbol of each, in this order. The first six must be these.
        MACRO NAME              ; NAME "name",code      a special form
        STI #SYMBOL_
        STI #@\2
        WORD \1
        ENDM
        MACRO NAMEF0            ; NAMEF0 "name",code    a function of no arguments,
        STI #FUN0
        STI #@\2
        WORD \1
        ENDM
        MACRO NAMEF1            ;   of one,
        STI #FUN1
        STI #@\2
        WORD \1
        ENDM
        MACRO NAMEF2            ;   and of two
        STI #FUN2
        STI #@\2
        WORD \1
        ENDM
        AT   BOOTTAB
        NAME "nil",NOTFN        ; (a name that has no code)
        NAME "t",NOTFN
        NAME "quote",S_QUOTE
        NAME ".",NOTFN
        NAME "define",S_DEFINE
        NAME "macro",S_MACRO
        NAME "if",S_IF
        NAME "lambda",S_LAMBDA
        NAME "setq",S_SETQ
        NAME "cond",S_COND
        NAME "let",S_LET
        NAME "and",S_AND
        NAME "or",S_OR
        NAME "progn",S_PROGN
        NAME "pp",S_PP
        NAMEF2 "cons",CONS_
        NAMEF1 "car",CAR
        NAMEF1 "cdr",CDR
        NAMEF2 "rplaca",RPLACA
        NAMEF2 "rplacd",RPLACD
        NAMEF2 "eq",EQ
        NAMEF2 "=",EQ
        NAMEF1 "atom",ATOM_
        NAMEF1 "null",NULL
        NAMEF1 "not",NULL
        NAMEF1 "number",NUMBERP
        NAMEF2 "+",ADD_
        NAMEF2 "-",SUB_
        NAMEF2 "*",MUL
        NAMEF2 "/",DIV
        NAMEF2 "mod",MOD
        NAMEF2 "<",LESS
        NAMEF2 ">",GREATER
        NAMEF1 "random",RANDOM
        NAMEF1 "print",PRINT
        NAMEF1 "princ",PRINC
        NAMEF0 "terpri",TERPRI
        NAMEF1 "emit",EMITN
        NAMEF0 "read",READ_
        NAMEF0 "key",KEYP
        NAMEF1 "eval",EVAL_
        NAMEF2 "apply",APPLY
        NAMEF1 "save",SAVE
        NAMEF1 "load",LOADF
        NAMEF0 "files",FILES
        NAMEF1 "delete",DELETE
        STI  #$FF
        STI  #0                 ; (to end the block)

        AT   PRELUDE
        TEXT PRELUDE.MIN
        STI  #0

; ---- Now the cells that must hold something.
        LML #<UNBOUND,#>UNBOUND ; what a name without a value has: like a name whose code is the error
        STI #SYMBOL_
        STI #@NOVALUE
        LDM WAIT0
        STI #@BACK0
        LDM F                   ; the registers from F to KNIL are nil
        LDA #5
BOOT1:  STI #<NIL
        STI #>NIL
        SUB #1
        JNZ BOOT1
        STI #<S_T               ; (MAR is on KT now) KT, KMARK, KQUOTE, KDOT, KDEFINE and KMACRO
        STI #>S_T
        STI #<MARKV
        STI #>MARKV
        STI #<N_QUOTE
        STI #>N_QUOTE
        STI #<N_DOT
        STI #>N_DOT
        STI #<N_DEFINE
        STI #>N_DEFINE
        STI #<N_MACRO
        STI #>N_MACRO
        LDM SYMEND
        STI #<SYMS
        STI #>SYMS
        LDM NAMEND              ; (the three symbols before nil do not exist. They have names all the same, of no length:
        STI #<NAMES+3           ;   nil's group of four starts there)
        STI #>NAMES+3
        LML #<NAMES,#>NAMES
        STI #0
        STI #0
        STI #0
        LML #<NIL-12,#>NAMELO   ; (that group's number: see SYMBOL)
        STI #<NAMES
        LML #<NIL-12,#>NAMEHI
        STI #>NAMES
        LDM KHEAD
        STI #0
        STI #0                  ; KTAIL
        STI #0                  ; COL
        STI #0                  ; OUTM
        STI #0                  ; IND
        LDM SDFLD               ; the card's folder is TXT for now: see start.asm
        STI #F_TXT
        LDM PROMPT
        STI #0
        LML #255,#>LBUF         ; the 0 that an emptied line is read from
        STI #0
; ---- The chains of symbols are empty, and the small numbers are numbers.
        LDM D
        STI #0
BOOT14: LML D,#>HEADS
        STI #0
        INC D
        JNZ BOOT14
        LML #0,#>SMALL
        LDA #0
BOOT15: STI #NUMBER_
        STI #@NOTFN
        STA M+
        STI #0
        ADD #1
        XOR #64
        JZ  BOOT16
        XOR #64
        JMP BOOT15
BOOT16:
; ---- The cells: all free, and with nothing in them, so that whatever the collector comes upon is a cell.
        LDM FREE
        STI #0
        STI #>HEAP-1            ; (see FINDCELL)
        LDM SCANEND
        STI #>HEAPEND-1
        LDM D
        STI #>HEAP
BOOT2:  LDA D
        LMH A
        LML #0
        LDA #0
BOOT3:  STI #1
        STI #0
        STI #0
        STI #0
        ADD #4
        JNZ BOOT3
        INC D
        XOR #>HEAPEND
        JNZ BOOT2
; ---- The names: each one in BOOTTAB becomes a symbol whose value is itself.
        LDM SRC
        STI #<BOOTTAB
        STI #>BOOTTAB
BOOT4:  CALL GETB
        STA X                   ; what kind of thing it is
        ADD #1
        JZ  BOOT6               ; $FF: the end of the table
        CALL GETB
        STA X+1                 ; the place of its code
        LDM D
        STI #1
        LDM HV
        STI #0
BOOT5:  CALL GETB
        AND #$7F
        LML D,#>TBUF
        STA M+
        ADDS HV
        INC D
        LDA CH
        JNN BOOT5               ; (the last character has its top bit on)
        LDA D
        SUB #1
        LML #0,#>TBUF
        STA M+
        CALL NEWSYM
        REGS V,X
        LDA #0
        CALL STORE
        REGS V,V
        LDA #2
        CALL STORE
        JMP BOOT4
BOOT6:  LDA #<M_HELLO
        CALL PSTR
        LDM MODE                ; the library is read first, as if it were typed
        STI #2
        LDM IPL
        STI #<REPL-1
        STI #>REPL-1
        LDM SRC
        STI #<PRELUDE
        STI #>PRELUDE
        JMP QUIET2
