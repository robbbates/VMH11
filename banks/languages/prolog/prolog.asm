; Prolog for VMH11. ROM bank 6.
;
; docs/prolog.md is the manual, and says how this works inside, with one question followed from Enter to its answer.
; This file has the heart of it: how the row of bytes that is a clause runs, how two things are made equal, and how it comes back
; to try the next clause. Then power-on. The rest is in files of their own:
;
;       prolog-ops.asm          the instructions that the core is written in
;       prolog-native.asm       routines that are too busy for the core: names, copying, looking for clauses
;       prolog-sums.asm         numbers of 32 bits
;       prolog-text.asm         characters, the keyboard, the screen and the card
;       prolog-gc.asm           the collector's inner part
;       prolog-core.asm         the core: reading, from a term to a row and back, most predicates. It runs in RAM
;       prolog-boot.asm         power-on, and prolog-unpack.asm, which it needs
;       prolog-names.txt        the names of what is built in, and the operators
;       LIBRARY.PL              what Prolog can say for itself. Power-on reads it, as if it were a file
;
; ---- What a term is
;   One word of 16 bits. Its high byte, and bit 0 of its low byte, say what it is:
;
;       $00             nothing yet: a cell of the heap that holds this is a variable without a value
;       $01 - $3D       an atom: the address of its 8 bytes in the table of symbols. If bit 0 is on it is a functor, f/2, which is never
;                       a term, but the first word of one
;       $3E, $3F        while a term becomes a row: a variable that has been seen (see WALK)
;       $40 - $7F       a small number: 14 bits, and so -8192 to 8191
;       $80 - $F3       if bit 0 is off, another cell: look there. If it is on, something with parts: the address of its first word, and 1
;
;   Something with parts is a row of words on the heap: its functor, and then its arguments. A list's pair has no functor: only its two
;   words, the first thing and the rest. A number of more than 14 bits is the functor BIG, and two words with its 32 bits.
;
; ---- Three things of the real machine are used all through:
;   LDA X+, LMP       X is a register pair, low half first: MAR = the address in it. LDA X+ leaves MAR on the high half, and LMP takes that and A
;   LMPA              LMP, and then LDA M+, in one instruction: a byte and a step less than the two
;   LDA C, LDM C+1, LMP     the same for a pair that is no register
;   Storing through a pointer. A has to hold the byte, so it cannot also bring the address to MAR. The low half comes from the pair's cell. The high
;                     half is first left in the page SCR, at the pointer's low byte, where LMH M+ fetches it. See POKE. SCR is used for nothing else

; ---- page $FE: the cells ----
; The 16 registers, in pairs. The first eight are what WPUSH puts away and WPOP brings back
W       = $00           ; a term: most routines work on this one, and leave their answer here
X       = $02           ; the second one, or an address
Y       = $04           ; an address
N       = $06           ; two bytes to hand
M       = $07
P       = $08           ; the instruction that is being done, in a clause's row
S       = $0A           ; where the next argument is read, or written
H       = $0C           ; the first free byte of the heap, which grows up
WP      = $0E           ; the work stack: see WPUSH
; What a choice point keeps, in its order: see PUSHCP
NARGS   = $10           ; how many arguments
ALT     = $11           ; the clause to try next
PREVB   = $13           ; the choice point before this one
CONT    = $15           ; the frame that says what comes after this call
CUTB    = $17           ; what ! goes back to: the choice point that was the newest when the clause was called
HB      = $19           ; where the heap was. What is older than this has to go on the trail when it gets a value
OLDTR   = $1B           ; where the trail was
F       = $1D           ; the functor that is being called
LAST    = $1F           ; the last clause that there was when it was called: later ones do not count
CPEND   = $21
SP      = $21           ; the stack, which grows down: its last byte that is in use
B       = $23           ; the newest choice point
TR      = $25           ; the trail: a list [Var|Older] on the heap
KEY     = $27           ; the first argument's key: see KEYOF
NLIVE   = $29           ; how many slots have to be kept for after this call. $FF: it is the last one, nothing comes after
MODE    = $2A           ; $80: arguments are built. 0: they are compared
UPP     = $2B           ; how deep in terms the row is: see I_DOWN
C       = $2D           ; the clause that was found
WPB     = $2F           ; where the work stack began
BODY    = $31           ; clause/2: what the body has to be,
HOLE    = $33           ;   and the cell where the next goal goes
ZERO    = $35           ; always 0, both
LN      = $37           ; how long it is
; The numbers of a sum: four bytes each, the lowest first
R0      = $39
R1      = $3A
R2      = $3B
R3      = $3C
Q0      = $3D
Q1      = $3E
Q2      = $3F
Q3      = $40
L0      = $41           ; comparing: the left one. Dividing: what is left over
L1      = $42
L2      = $43
L3      = $44
CNT     = $45
SGN     = $46
OPC     = $47           ; the place of what is to be done
; From a term to a row
RP      = $48           ; where the next byte of the row goes, in the page ROWB
NV      = $49           ; how many variables have a slot
PASS    = $4A           ; 0: only counting. 1: writing
KHDR    = $4B           ; how long the header of this piece is
PATCH   = $4C           ; the last piece's address of the next one is to be put here
BLK     = $4E           ; the row's first block
RKEY    = $50           ; its key
REST    = $52           ; the goals that are still to do
GOAL    = $54
TRSAVE  = $56           ; the trail and the heap, as they were before
HSAVE   = $58
; Room for rows and names
DBAT    = $5A           ; where the search for room begins: at the block that was given out last
DBPAGE  = $5B           ;   and its page
SYMEND  = $5C           ; where the next symbol goes
GONE    = $5E           ; how many clauses were retracted since the last SWEEP
DBLOW   = $5F           ; the lowest page that has any rows or names
RECS    = $60           ; the newest record of findall
BALL    = $62           ; what was thrown, as a row
; Six that K_CLEAN makes 0, two at a time
SMODE   = $64           ; where the text comes from: 0 the keyboard, 1 a file, 2 the ROM's library, 3 TBUF
OUTM    = $65           ; where EMIT sends: 0 the screen, 1 a file on the card
SYSF    = $66           ; $80 while power-on reads the library
STAMP   = $67           ; which file is being read, by a number: see ADDCL
TRACE   = $68
DECO    = $69           ; not 0: a clause's body is being built as a term, and not run
; Symbols
NP      = $6A           ; a name
AR      = $6C           ; how many arguments
HASH    = $6D
; Reading
UNG     = $6E           ; a character that was read and is given back
TUN     = $6F           ; not 0: the last token was given back
CH      = $70           ; the last character that was read
SRC     = $71           ; where the next one is
TK      = $74           ; the last token: what kind,
TV      = $75           ;   and what it is
FNCT    = $77           ; not 0: a bracket follows with no space before it
LPR     = $78           ; how loosely the term that was read is bound: 0 to 1200
RES     = $7A           ; the term that was read
OPR     = $7C           ; an operator's line in the table,
OPT     = $7D           ;   and its type
VARL    = $7E           ; the variables of what is read: the cell where their list starts,
VHOLE   = $80           ;   and the one where it goes on
LINE    = $82           ; the number of the line in the file
EMSG    = $84           ; what is wrong with the text
CHO     = $85           ; the character EMIT sends
LASTC   = $86           ; what kind of character was sent last
COL     = $87
KHEAD   = $88
KTAIL   = $89
LI      = $8A
RN      = $8B           ; random's number
D       = $8D
PROMPT  = $8E
LFOK    = $8F
PRE     = $90           ; not 0: the last thing that was written is an operator before its term: see P_LP
PCH     = $91           ; the bracket that came next, or 0: see PUNCT
RADIX   = $92
QCH     = $93
QEND    = $94
QUOTE   = $95
MS      = $96
OUTP    = $97
; The instructions of the core
T       = $99
K1      = $9A
K2      = $9B
K3      = $9C
KP      = $9D           ; two bytes
RSP     = $9F           ; DO's stack: what BACK goes back to
LINKS   = $A0           ; 14 bytes: it is never deeper than 6
ROWP    = $AE           ; the row that waits while the core runs
MAXP    = $B0           ; reading: how loosely the term may be bound,
LEFT    = $B2           ;   what there is of it so far,
ATOM    = $B4           ;   the name before a bracket, or where a list goes on
OPP     = $B6           ; how loosely an operator binds
; The card's cells: sd.asm says what each is
SDS     = $B8
SDB     = $B9
SDSEL   = $BA
SDP     = $BB
SDTO    = $BC
SDIDLE  = $BE
SDN     = $BF
SDW     = $C1
SDT     = $C2
SDNB    = $C3
SDQ     = $C4
SDJ     = $C5
SLOT    = $C6
DOFF    = $C7
DSEC    = $C8
C0      = $C9
C1      = $CA
C2      = $CB
C3      = $CC
C4      = $CD
C5      = $CE
SDY     = $CF
SDPRE   = C0-40
NEED    = $EC           ; how many bytes are wanted. (The other half is 0)
FILENO  = $EB           ; how many times something was read in: see P_STAMP
MAPPG   = $EA           ; where the collector's map begins
ELINE   = $E8           ; the line of a file that a message is about
        RETURNS $D1,$E7 ; the ways back from routines: the assembler gives them out
RBR     = $F8           ; UART: character in, or out. With the speed switch on: the divisor,
DLM     = $F9           ;   low half here and high half here
FCR     = $FA           ; its 16-character buffers
LCR     = $FB           ; bit 7 is the speed switch
MCR     = $FC           ; bit 5: it works RTS and CTS by itself. Bit 1: RTS
LSR     = $FD           ; bit 0 = a character is waiting, bit 5 = ready to send
MSR     = $FE           ; bit 7 = the card's data line, upside down

; ---- the rest of RAM ----
HASHES  = $0000         ; to find a symbol by its name: 128 chains
SYMS    = $0100         ; the symbols, 8 bytes each, growing up
DBTOP   = $68           ; rows, names and what else is kept lie below this page, growing down
CORE    = $6800         ; the core: see prolog-core.asm
HEAP    = $8000         ; the heap, growing up
STKTOP  = $F100         ; the stack, growing down to meet it
CLASS   = $F100         ; what kind of character each of the first 128 is
UPHI    = $F200         ; I_DOWN's stack: high halves, low halves
UPLO    = $F300
SLOTLO  = $F400         ; the variables of the clause that is running: their low bytes,
SLOTHI  = $F500         ;   and their high ones
ROWB    = SLOTLO        ; a row that is being made. (Nothing runs then, so there is room)
ARGS    = $F600         ; the arguments of a call: 2 bytes each
OPS     = $F700         ; the operators: 64 of 4 bytes
SDBUF   = $F800         ; the card: a sector, two pages long. Its two bytes of checksum run on into the next page, which is only
SDEND   = $FA00         ;   scratch
SCR     = $FA00         ; scratch, for storing through a pointer: see the top. (SPACE may run on into the next page, for 16 bytes, which are not used)
MSGS    = $FB00         ; messages, and some short rows
LBUF    = $FC00         ; the line that was typed, with a CR and a 0 after it
KBUF    = $FD00         ; keys that have come and not been used
TBUF    = $FF00         ; a name being read: its length, and its characters. And a file's name
SDNAME  = TBUF

; ---- what a block of the lower half is, by its second byte: see ALLOC
MINFREE = 14            ; the collector runs when fewer pages than this are left between the heap and the stack. It needs 9
FREE_   = 0
MORE    = 1             ; (and there is another piece)
NAME_   = 2
PRED_   = 4
CLAUSE_ = 8
TEMP_   = 16            ; a row that nobody may miss: what findall has found, or what was thrown
DEAD_   = 32            ; a clause that was retracted,
PIN_    = 64            ;   and that somebody may still look at: see SWEEP
PART_   = 128           ; a clause's later pieces

; ---- the kinds of characters
CK_SPACE = 0
CK_LOW  = 1             ; a small letter,
CK_UP   = 2             ;   a capital or _,
CK_DIGIT = 3            ;   a digit,
CK_SYM  = 4             ;   one of those that go together to make a name, as :- does,
CK_SOLO = 5             ;   one that is always alone
QUOTE_  = 39            ; '

; ---- the types of operators: where they stand, and which of what is beside them may bind as loosely as they do: y may
XFX     = $00
XFY     = $10
YFX     = $20
FY      = $40
FX      = $50

; ============================================================
;  Macros
; ============================================================
        MACRO COPY              ; COPY d,s: d = s
        LDA \2
        STA \1
        LDA \2+1
        STA \1+1
        ENDM
        MACRO PEEK              ; PEEK d,s: d = the word at the address in s, which is a register. (A word never lies across two pages)
        LDA \2+
        ADD #1
        LMPA
        STA \1+1
        LDA \2+
        LMPA
        STA \1
        ENDM
        MACRO PEEK2             ; PEEK2 d,s: the same for the word at s + 2: a clause's next one, a symbol's name. (d and s must be two)
        LDA \2+
        ADD #3
        LMPA
        STA \1+1
        LDA \2+
        ADD #2
        LMPA
        STA \1
        ENDM
        MACRO POKE              ; POKE d,s: the word at the address in d = s: see the top
        LDA \1+1
        LML \1,#>SCR
        STA M+
        STA M+
        LDA \2
        LML \1,#>SCR
        LMH M+
        STA M+
        LDA \2+1
        LML \1,#>SCR
        INM
        LMH M+
        STA M+
        ENDM
        MACRO POKE0             ; POKE0 d: the word there = 0: a variable without a value. d is a register
        LDA \1+
        LMP
        STI #0
        STI #0
        ENDM
        MACRO PUTB              ; PUTB: the byte A goes to where Y points, and Y moves on. The page has been left in SCR
        LML Y,#>SCR
        LMH M+
        STA M+
        INC Y
        ENDM
        MACRO GETBY             ; GETBY: Y moves on, inside its page, and A = the byte there
        INC Y
        LMPA
        ENDM
        MACRO FIELD             ; FIELD r,n: A = the byte at r + n, in the same page
        LDA \1+
        ADD #\2
        LMPA
        ENDM
        MACRO ROWWAYS           ; the DISP that follows goes to an instruction of a row or of the core. (The assembler wants to know, to see which routines can be under way together)
        WAYS I_*,C_*
        ENDM
        MACRO CALLWAYS          ; the DISP that follows goes to a predicate
        WAYS P_*
        ENDM
        MACRO INTO              ; INTO a: from machine code into the core, at a
        LDM P
        STI #<\1
        STI #>\1
        JMP CORE1
        ENDM
        MACRO ADV               ; ADV n: on to the instruction n bytes further. (A row's piece lies in one page)
        LDA #\1
        ADDS P
        ROWWAYS
        LMPD
        ENDM
        MACRO ADV1              ; ADV1: on to the next byte. NXD P does it all: P + 1, and to the place that the byte there names. (Only when P goes
        ROWWAYS                 ;   into its next page does it not jump, and the two lines behind it do. A row's piece lies in one page, so here that never happens)
        NXD P
        LDA P+
        LMPD
        ENDM
        MACRO WORDOF            ; WORDOF d: d = the word after the instruction's code
        FIELD P,1
        STA \1
        FIELD P,2
        STA \1+1
        ENDM
        MACRO SLOTW             ; SLOTW: the slot N = W
        LDA W
        LML N,#>SLOTLO
        STA M+
        LDA W+1
        LML N,#>SLOTHI
        STA M+
        ENDM
        MACRO TRAIL             ; TRAIL a: the variable at X is about to get a value. If it is older than the newest choice point it has to be
        LDA X                   ;   unbound again when we come back there: so it goes on the trail. If not, go to a
        SUB HB
        LDA X+1
        SBB HB+1
        JNC \1
        CALL TRAILIT
        ENDM
        MACRO CONST             ; CONST d,w: d = this word
        LDM \1
        STI #<\2
        STI #>\2
        ENDM
        MACRO WPUT              ; WPUT r: the next byte
        LDA \1
        LML WP,#>SCR
        LMH M+
        STA M+
        INC WP
        ENDM
        MACRO WGET              ; WGET r: the same, to fetch it
        LDA WP+
        LMPA
        STA \1
        INC WP
        ENDM
        MACRO SDGET             ; what the card's routines ask of this ROM: see sd.asm. The next byte to write
        LDA SDY
        INM
        LMPA
        JMP \1
        ENDM
        MACRO SDPUT             ;   a byte that was read
        LDA SDY+1
        LML SDY,#>SCR
        STA M+
        LDA SDT
        LML SDY,#>SCR
        LMH M+
        STA M+
        ENDM
        MACRO SDSTEP
        LDA #1
        ADDS SDY
        LDA #0
        ADCS SDY+1
        ENDM
        MACRO SDPTR
        LDM SDY
        STI #<SDBUF
        STI #>SDBUF
        ENDM
        MACRO SDDPTR
        ENDM

        JMP RESET

; ============================================================
;  The instructions of a row
;
;  A clause is a row of bytes. Each instruction is one byte, the place of its code here, and then its operands. DISP leaves MAR on the first
;  of those. The head's arguments come first, one instruction or more for each. There are two ways of doing them:
;
;       MODE = 0        compare: S points at the argument that was given
;       MODE = $80      build: S points at where the argument is wanted
;
;  A head starts by comparing. If the clause has f(X) where the call has a variable, there is nothing to compare, and f(X) is built, and
;  given to the variable. Then it goes back to comparing. The arguments of a body's goal are always built, in the page ARGS.
; ============================================================
; ---- FIRST n: a variable, for the first time. Comparing: the slot takes what is there. Building: a new variable
        PLACE
I_FIRST:
        LDA M+
        STA N
        LDA MODE
        JNZ FIRSTW
        CALL GETS
FIRST2: SLOTW
        ADV 2
        LOOSE
FIRSTW: LDA S+1
        XOR #>ARGS
        JZ  FIRSTA
        POKE0 S                 ; inside a term its own cell is the variable
        COPY W,S
        CALL GETS/STEPS,FIRST2
        LOOSE
FIRSTA: CALL NEWVAR             ; an argument is no cell of the heap, so the variable gets one there
        SLOTW
PUTS2:  CALL PUTS
        ADV 2
; ---- AGAIN n: a variable that has its value
        PLACE
I_AGAIN:
        LDA M+
        STA N
        LML A,#>SLOTHI
        LDA M+
        STA W+1
        LML N,#>SLOTLO
        LDA M+
        STA W
AGAIN1: LDA MODE
        JNZ PUTS2
        COPY X,W
        CALL GETS
        CALL UNIFY
        JNZ FAIL
        ADV 2
; ---- VOID: a variable that comes only once
        PLACE
I_VOID: LDA MODE
        JZ  VOID1
        LDA S+1
        XOR #>ARGS
        JNZ VOID2
        CALL NEWVAR
        CALL PUTS
        ADV1
        LOOSE
VOID1:  CALL GETS/STEPS
        ADV1
        LOOSE
VOID2:  POKE0 S
        JMP VOID1
; ---- CONST lo,hi: an atom or a small number
        PLACE
I_CONST:
        LDA MODE
        JNZ CONSTW
        CALL GETS
        CALL DEREF
        JZ  CONST3
        JN  FAIL
        FIELD P,1
        XOR W
        JNZ FAIL
        FIELD P,2
        XOR W+1
        JNZ FAIL
        ADV 3
        LOOSE
CONST3: COPY X,W                ; a variable was given: it becomes this
        WORDOF W
        CALL BINDX
        ADV 3
        LOOSE
CONSTW: WORDOF W
        CALL PUTS
        ADV 3
; ---- LIST: a pair. The next two instructions are for its two words
        PLACE
I_LIST: LDA MODE
        JNZ LISTW
        CALL GETS
        CALL DEREF
        JZ  LIST5
        JNN FAIL
        LDA W+                  ; is it a pair? W is odd: so it points at the high byte of the first word
        LMPA
        JZ  LIST3               ; (a variable)
        SUB #$40
        JNC LIST3
        LDA W+
        SUB #1
        LMPA
        SHR A
        JC  FAIL                ; a functor
LIST3:  LDA W                   ; S = the pair: W - 1
        SUB #1
        STA S
        LDA W+1
        STA S+1
        ADV1
        LOOSE
LIST5:  COPY X,W                ; a variable: it becomes a new pair
        CALL BINDTOP
LIST7:  COPY S,H
        LDA #4
        CALL BUMP
        LDM MODE
        STI #$80
        ADV1
        LOOSE
LISTW:  CALL PUTTOP,LIST7
; ---- STRUCT lo,hi: something with this functor. The instructions for its arguments follow
        PLACE
I_STRUCT:
        LDA MODE
        JNZ STRUCTW
        CALL GETS
        CALL DEREF
        JZ  STRUCT5
        JNN FAIL
        CALL FIRSTW_            ; Y = its first word
        FIELD P,1
        XOR Y
        JNZ FAIL
        FIELD P,2
        XOR Y+1
        JNZ FAIL
        LDA W                   ; S = its first argument: W + 1
        ADD #1
        STA S
        LDA W+1
        ADC #0
        STA S+1
        ADV 3
        LOOSE
STRUCT5:
        COPY X,W
        CALL BINDTOP
STRUCT7:
        WORDOF Y
        CALL NEWST              ; the functor, and room for the arguments. X = the first of them
        COPY S,X
        LDM MODE
        STI #$80
        ADV 3
        LOOSE
STRUCTW:
        CALL PUTTOP,STRUCT7
; ---- BIG b0,b1,b2,b3: a number of 32 bits
        PLACE
I_BIG:  LDA M+
        STA R0
        FIELD P,2
        STA R1
        FIELD P,3
        STA R2
        FIELD P,4
        STA R3
        CALL MKNUM              ; W = the number
        LDA #3
        ADDS P                  ; (with the 2 that AGAIN adds)
        JMP AGAIN1              ; and now it is like a variable that has a value
; ---- DOWN: what comes next has parts, and it is not the last argument: so S has to come back here. It goes on the stack UPLO and UPHI with the
;      mode. (The top bit of S is always 1, so that is where the mode is.) UP: that term is done, and so are the terms inside it that were
;      last arguments. A list of a thousand things in a clause is all last arguments, and needs no room at all.
        PLACE
I_DOWN: LDA S
        ADD #2
        LML UPP,#>UPLO
        STA M+
        LDA S+1
        ADC #0
        XOR MODE
        LML UPP,#>UPHI
        STA M+
        INC UPP
        ADV1
        PLACE
I_UP:   DEC UPP
        LML A,#>UPLO
        LDA M+
        STA S
        LML UPP,#>UPHI
        LDA M+
        JN  UP1
        OR  #$80
        STA S+1
        LDM MODE
        STI #$80
        ADV1
        LOOSE
UP1:    STA S+1
        LDM MODE
        STI #0
        ADV1
; ---- NECK: the head fits. From here on arguments are built
        PLACE
I_NECK: LDM MODE
        STI #$80
        LDM S
        STI #<ARGS
        STI #>ARGS
        LDA DECO
        JNZ DNECK
        ADV1
; ---- while $cl builds a clause's body as a term, the instructions of the body go to the core
        LOOSE
DNECK:  COPY ROWP,P
        INTO K_DNECK
        LOOSE
DGOAL:  COPY ROWP,P
        INTO K_DGOAL
        LOOSE
DCUT:   COPY ROWP,P
        INTO K_DCUT
        LOOSE
DEND:   INTO K_DEND
; ---- GO lo,hi: the row goes on in another piece
        PLACE
I_GO:   WORDOF X
        COPY P,X
        JMP NEXT
; ---- CALL m,lo,hi: a goal that is not the last. m slots have to be kept, if it is a rule's. EXEC lo,hi: the last goal.
;      The functor's own bytes say where to go: byte 5 of a symbol is a place. For a rule's name that is P_USER, for what is built in its own code, and
;      for a name with no rules P_UNDEF. (OR #5 does for 8n, an atom, and for 8n+1, a functor.)
        PLACE
I_CALL: LDA M+
        STA NLIVE
        LDA #4
        ADDS P
        SUB #2
        LMPA
        STA F
        LDA P+
        SUB #1
        LMPA
        STA F+1
        LDA DECO
        JNZ DGOAL
GOF:    LDA F                   ; (what is built in may have a byte of its own after the place: MAR is on it then)
        OR  #5
        LDM F+1
        CALLWAYS
        LMPD
        PLACE
I_EXEC: LDA M+
        STA F
        FIELD P,2
        STA F+1
        LDM NLIVE
        STI #$FF
        LDA DECO
        JNZ DGOAL
        JMP GOF
; ---- CUT: !
        PLACE
I_CUT:  LDA DECO
        JNZ DCUT
        CALL CUT
        LDA #1
        ADDS P
        JMP OK1
; ---- PROCEED: the clause is done. On with what its frame says
        PLACE
I_PROCEED:
        LDA DECO
        JNZ DEND
PROCEED:
        COPY Y,CONT
        DEC Y                   ; (GETBY steps before it looks)
        GETBY
        STA P
        GETBY
        STA P+1
        GETBY
        STA CONT
        GETBY
        STA CONT+1
        GETBY
        STA CUTB
        GETBY
        STA CUTB+1
        GETBY
        JZ  PROC2
        STA M
        LDM N
        STI #0
PROC1:  GETBY
        LML N,#>SLOTLO
        STA M+
        GETBY
        LML N,#>SLOTHI
        STA M+
        INC N
        XOR M
        JNZ PROC1
PROC2:  CALL SETSP
OK1:    LDM MODE
        STI #$80
        LDM S
        STI #<ARGS
        STI #>ARGS
NEXT:   LDA P+
        ROWWAYS
        LMPD
; ---- OK: what is built in has done its work. On with the clause, or, if this was its last goal, with what comes after
        LOOSE
OK:     LDA NLIVE
        JN  PROCEED
        JMP OK1

; ============================================================
;  A call
; ============================================================
; ---- FRAME: what comes after this call is put away: P, CONT, CUTB, and as many slots as NLIVE says. CONT = that frame.
;      A frame, and a choice point, lies inside one page. It is never changed afterwards: see the manual.
        LOOSE
FRAME:  LDA NLIVE
        ADD A
        ADD #7
        CALL SPACE
        LDA P
        PUTB
        LDA P+1
        PUTB
        LDA CONT
        PUTB
        LDA CONT+1
        PUTB
        LDA CUTB
        PUTB
        LDA CUTB+1
        PUTB
        LDA NLIVE
        PUTB
        LDM N
        STI #0
FRAME1: LDA N
        XOR NLIVE
        JZ  FRAME2
        LDA SP+1
        LML Y,#>SCR
        STA M+
        STA M+
        LML N,#>SLOTLO
        LDA M+
        PUTB
        LML N,#>SLOTHI
        LDA M+
        PUTB
        INC N
        JMP FRAME1
        LOOSE
FRAME2: COPY CONT,SP
        LDM NLIVE
        STI #$FF
        RET FRAME
; ---- SPACE: A bytes on the stack, inside one page. Y = SP = the first of them, and the page is in SCR for the first 17
        LOOSE
SPACE:  STA N
        LDA SP
        SUB N
        JNC SPACE1
        LDA SP+1                ; it goes into the next page down
        SUB #1
        STA SP+1
        SUB H+1
        SUB #2
        JC  E_ROOM
        LDA #0
        SUB N
SPACE1: STA SP
        STA Y
        LDA SP+1
        STA Y+1                 ; (17 in a row, and no loop: a program that searches spends its time here)
        LML Y,#>SCR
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
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        RET SPACE
; ---- SETSP: the stack is as long as it has to be: down to the frame or the choice point that is the lower
        LOOSE
SETSP:  LDA CONT
        SUB B
        LDA CONT+1
        SBB B+1
        JC  SETSP1
        COPY SP,B
        RET SETSP
        LOOSE
SETSP1: COPY SP,CONT
        RET SETSP
; ---- CUT: no choice point that is newer than CUTB counts any more
        LOOSE
CUT:    LDA B
        XOR CUTB
        JNZ CUT1
        LDA B+1
        XOR CUTB+1
        JZ  CUT2
CUT1:   COPY B,CUTB
        CALL SETHB
        CALL SETSP
; ---- And the trail: what a choice point that is gone wanted unbound is of no use to the ones before it, if the variable is newer than they are. It has to go, for
;      whatever is on the trail stays in memory: a loop that cuts would fill it, round by round.
CUT3:   CALL NEWEST
        LDA W
        SUB HB
        LDA W+1
        SBB HB+1
        JC  CUT2                ; it is older
        CALL GETS
        COPY TR,W
        JMP CUT3
        LOOSE
CUT2:   RET CUT
        LOOSE
NEWEST: LDA TR                  ; W = the variable that was put on the trail last. S = the word behind it
        SUB #1
        STA S
        LDA TR+1
        STA S+1
        CALL GETS
        RET NEWEST
        LOOSE
SETHB:  COPY Y,B                ; HB = where the heap was at the newest choice point
        FIELD Y,HB-NARGS
        STA HB
        FIELD Y,HB+1-NARGS
        STA HB+1
        RET SETHB

; ---- P_USER: a predicate that is made of clauses is called. Its arguments are in ARGS.
        PLACE
P_USER: LDA NLIVE
        JN  USER1
        CALL FRAME
USER1:  COPY CUTB,B
        LDA SP+1
        SUB H+1
        SUB #MINFREE
        JC  SLOW
        LDA LSR                 ; (a key may be Ctrl-C)
        AND #1
        JNZ SLOW
USER3:  LDA TRACE
        JNZ TRACED
USER2:  CALL RECORD             ; Y = the predicate's record
        PEEK X,Y
        FIELD Y,2
        STA LAST
        FIELD Y,3
        STA LAST+1
        CALL KEYOF
        LDA X+1
        JZ  FAIL
        CALL FINDC/FIND1
        JZ  FAIL
; ---- X is a clause that may fit. Is there another one after it? Only then is a choice point needed.
        COPY C,X
        CALL FINDC
        JZ  RUN
        COPY ALT,X
        CALL PUSHCP
RUN:    LDM MODE                ; compare, and UPP: no term is being gone through yet
        STI #0
        STI #0
        LDA C                   ; the clause's row begins after its header
        ADD #6
        STA P
        LDA C+1
        STA P+1
        LDM S
        STI #<ARGS
        STI #>ARGS
        JMP NEXT
        LOOSE
SLOW:   LDA LSR
        AND #1
        JZ  SLOW1
        CALL POLL
SLOW1:  LDA SP+1
        SUB H+1
        SUB #MINFREE
        JNC USER3
        INTO K_GC               ; (it goes on at USER3)
        LOOSE
RECORD: LDA F                   ; Y = the record of the predicate F: bytes 6 and 7 of its symbol
        OR  #1
        ADD #5
        LDM F+1
        LMPA
        STA Y
        LDA F
        OR  #7
        LDM F+1
        LMPA
        STA Y+1
        RET RECORD
; ---- KEYOF: KEY = what the first argument is, as clauses have it in their headers: the constant itself, the functor, F_DOT for a pair, and 0
;      for a variable. (The argument is looked up once and for all here.)
        LOOSE
KEYOF:  LDM KEY
        STI #0
        STI #0
        LDA F
        SHR A
        JNC KEYOF9              ; an atom: it has no arguments
        CALL DEREF/ARG1
        JZ  KEYOF8
        JN  KEYOF2
        COPY KEY,W
KEYOF8: LDA W
        LML #0,#>ARGS
        STA M+
        LDA W+1
        LML #1,#>ARGS
        STA M+
KEYOF9: RET KEYOF
        LOOSE
KEYOF2: CALL FIRSTW_
        JZ  KEYOF3
        COPY KEY,Y
        JMP KEYOF8
        LOOSE
KEYOF3: CONST KEY,F_DOT
        JMP KEYOF8
; ---- FINDC: X = the next clause after X that may fit, by its key. A = 0: there is none. FIND1: X itself may be it.
        LOOSE
FINDC:  LDA X
        XOR LAST
        JNZ FIND3
        LDA X+1
        XOR LAST+1
        JZ  FIND9
FIND3:  FIELD X,3
        STA N
        FIELD X,2
        STA X
        LDA N
        STA X+1
        JZ  FIND9
FIND1:  FIELD X,5               ; its key, the high byte
        JZ  FIND8               ; 0: a variable, which fits anything
        JN  FINDC               ; $FF: it was retracted
        XOR KEY+1
        JNZ FIND4
        FIELD X,4
        XOR KEY
        JZ  FIND8
FIND4:  LDA KEY+1
        JNZ FINDC               ; they are different, and neither is a variable
FIND8:  LDA #1
FIND9:  RET FINDC
; ---- PUSHCP: a choice point: all that has to be as it is now, when we come back to try ALT
        LOOSE
PUSHCP: CALL ARITY
        STA NARGS
        ADD A
        ADD #CPEND-NARGS
        CALL SPACE
        COPY PREVB,B
        COPY HB,H
        COPY OLDTR,TR
        LDM N
        STI #NARGS
PUSHCP2:
        LML N
        LDA M+
        PUTB
        INC N
        XOR #CPEND
        JNZ PUSHCP2
        LDA NARGS
        JZ  PUSHCP9
        LDM N
        STI #0
PUSHCP3:
        LDA SP+1
        LML Y,#>SCR
        STA M+
        STA M+
        LML N,#>ARGS
        LDA M+
        PUTB
        INC N
        LML A,#>ARGS
        LDA M+
        PUTB
        INC N
        DEC NARGS
        JNZ PUSHCP3
PUSHCP9:
        COPY B,SP
        RET PUSHCP
        LOOSE
ARITY:  LDA F                   ; A = how many arguments the functor F has: byte 4 of its symbol. (An atom's has 0 there)
        OR  #1
        ADD #3
        LDM F+1
        LMPA
        RET ARITY

; ---- FAIL: this way does not work. Back to the newest choice point, with everything as it was then, and on with the next clause
        PLACE
I_FAIL:
FAIL:   LDM DECO
        STI #0
        COPY Y,B
        DEC Y
        LDM N
        STI #NARGS
FAIL1:  GETBY
        LML N
        STA M+
        INC N
        XOR #CPEND
        JNZ FAIL1
        COPY H,HB
        CALL UNTRAIL
        LDA NARGS
        JZ  FAIL3
        ADD A
        STA M
        LDM N
        STI #0
FAIL2:  GETBY
        LML N,#>ARGS
        STA M+
        INC N
        XOR M
        JNZ FAIL2
FAIL3:  COPY C,ALT              ; (A is its page)
        SUB #>CORE
        JNC FAIL5               ; the core's: there is only that one
        CALL KEYOF
        COPY X,C
        CALL FINDC
        JZ  FAIL5
        COPY SP,B               ; one more after that: the choice point stays, with that one in it
        LDA B
        ADD #ALT-NARGS
        STA Y
        LDA B+1
        LML Y,#>SCR
        STA M+
        STA M+
        LDA X
        PUTB
        LDA X+1
        PUTB
        JMP RUN
        LOOSE
FAIL5:  COPY B,PREVB            ; it is the last: the choice point goes
        CALL SETHB
        CALL SETSP
        JMP RUN
; ---- UNTRAIL: every variable that got its value since OLDTR is unbound again
        LOOSE
UNTRAIL:
        LDA TR
        XOR OLDTR
        JNZ UNTR1
        LDA TR+1
        XOR OLDTR+1
        JZ  UNTR9
UNTR1:  CALL NEWEST
        POKE0 W
        CALL GETS
        COPY TR,W
        JMP UNTRAIL
        LOOSE
UNTR9:  RET UNTRAIL
        LOOSE
TRAILIT:                        ; the variable at X goes on the trail
        POKE H,X
        LDA #2
        CALL BUMP
        POKE H,TR
        LDA H                   ; (the pair began 2 bytes earlier, and 1 is added for something with parts)
        SUB #1
        STA TR
        LDA H+1
        SBB #0
        STA TR+1
        LDA #2
        CALL BUMP
        RET TRAILIT

; ============================================================
;  Cells, and what they lead to
; ============================================================
; ---- GETS: W = the argument at S. A variable without a value is its own cell. S moves on. STEPS: S only moves on
        LOOSE
GETS:   LDA S+
        ADD #1
        LMPA
        JZ  GETS1
        STA W+1
        LDA S+
        LMPA
        STA W
STEPS:  LDA #2
        ADDS S
        JNC GETS9
        INC S+1
GETS9:  RET GETS
        LOOSE
GETS1:  COPY W,S
        JMP STEPS
; ---- DEREF: W = what W leads to, through any number of variables that have a value. A = 0: a variable that has none, and W is its cell.
;      A < $80: an atom or a small number. A >= $80: something with parts.
;      ARG1, ARG2, ARG3: the same for an argument of what is built in: CALL DEREF/ARG2
        LOOSE
ARG3:   LDA #4
        JMP ARGN
        LOOSE
ARG2:   LDA #2
        JMP ARGN
        LOOSE
ARG4:   LDA #6
        JMP ARGN
        LOOSE
ARG1:   LDA #0
ARGN:   STA N
        LML A,#>ARGS
        LDA M+
        STA W
        LML N,#>ARGS
        INM
        LDA M+
        STA W+1
DEREF:  LDA W+1
        JNN DEREF9
        LDA W
        SHR A
        JC  DEREF8
DEREF1: LDA W+
        ADD #1
        LMPA
        JZ  DEREF9
        STA N
        LDA W+
        LMPA
        STA W
        LDA N
        STA W+1
        JNN DEREF9
        LDA W
        SHR A
        JNC DEREF1
DEREF8: LDA W+1
DEREF9: RET DEREF
        LOOSE
DEREFX: LDA X+1                 ; the same for X
        JNN DERX9
        LDA X
        SHR A
        JC  DERX8
DERX1:  LDA X+
        ADD #1
        LMPA
        JZ  DERX9
        STA N
        LDA X+
        LMPA
        STA X
        LDA N
        STA X+1
        JNN DERX9
        LDA X
        SHR A
        JNC DERX1
DERX8:  LDA X+1
DERX9:  RET DEREFX
; ---- FIRSTW_: W has parts. Y = its first word, and A = 0 if that is no functor: then W is a pair
        LOOSE
FIRSTW_:
        LDA W+
        SUB #1
        LMPA
        STA Y
        LDA W+                  ; (W is odd: it points at the high byte)
        LMPA
        STA Y+1
        SUB #$40
        JNC FIRSTW1
        LDA Y+1
        JZ  FIRSTW2             ; a variable
        LDA Y
        AND #1
        RET FIRSTW_
        LOOSE
FIRSTW1:
        LDA #0
FIRSTW2:
        RET FIRSTW_
        LOOSE
TOPW:   LDA H                   ; W = what will lie at the top of the heap, as something with parts
        ADD #1
        STA W
        LDA H+1
        STA W+1
        RET TOPW
        LOOSE
NEWVAR: POKE0 H                 ; W = a new variable
        COPY W,H
        LDA #2
        CALL BUMP
        RET NEWVAR
; ---- NEWST: a term with the functor Y at the top of the heap. X = where its first argument goes. (W = TOPW before this is the term)
        LOOSE
NEWST:  POKE H,Y
        LDA H
        ADD #2
        STA X
        LDA H+1
        ADC #0
        STA X+1
        LDA Y+                  ; how many arguments: byte 4 of its symbol, and Y is 8n + 1
        ADD #3
        LMPA
        ADD #1
        ADD A
        JNC NEWST1
        INC H+1                 ; (256 bytes and more)
NEWST1: CALL BUMP
        RET NEWST
; ---- BUMP: the top of the heap is A bytes higher. There always has to be a page free above it
        LOOSE
BUMP:   ADDS H
        JNC BUMP9
        INC H+1
        LDA SP+1
        SUB H+1
        SUB #2
        JC  E_ROOM
BUMP9:  RET BUMP

; ============================================================
;  UNIFY: W and X are made equal. A = 0: they are
;
;  Two constants have to be the same. A variable becomes the other thing. Two things with parts have to have the same functor, and then
;  every argument of the one is made equal to that of the other. A routine cannot call itself: so while the first argument is done, where the others
;  are waits on the work stack. The last argument needs nothing there, and so a list of any length needs no room.
; ============================================================
        LOOSE
UNIFY:  LDM WPB+1               ; (the work stack is not taken before it is needed)
        STI #0
        JMP UNIFY4
        LOOSE
UNIBAD: LDA #1
UNI9:   RET UNIFY
        LOOSE
BINDX:  TRAIL BINDX1            ; the variable X = W
BINDX1: POKE X,W
        RET BINDX
        LOOSE
BINDTOP:                        ; the variable X = what will lie at the top of the heap
        TRAIL BINDT1            ; (first the trail, for that takes room at the top)
BINDT1: CALL TOPW
        CALL BINDX/BINDX1
        RET BINDTOP
        LOOSE
PUTTOP: CALL TOPW               ; the same for the word at S
        CALL PUTS
        RET PUTTOP
        LOOSE
PUTS:   POKE S,W                ; the word at S = W, and S moves on
        LDA #2
        ADDS S
        JNC PUTS9
        INC S+1
PUTS9:  RET PUTS
        LOOSE
BINDW:  CALL DEREFX             ; W is a variable. If X is one too, the younger becomes the older: so nothing old ever points at something newer that
        JNZ BINDW3              ;   goes away sooner
        LDA W
        SUB X
        STA N
        LDA W+1
        SBB X+1
        JC  BINDW5              ; W is the older
        OR  N
        JZ  BINDW9              ; they are the same
BINDW3: COPY Y,W
        COPY W,X
        COPY X,Y
BINDW5: CALL BINDX
BINDW9: RET BINDW
        LOOSE
UNIPART:
        LDA WPB+1
        JNZ UNIP1
        CALL WPINIT
UNIP1:  CALL FIRSTW_            ; Y = W's first word, and OPC says whether it is a pair
        STA OPC
        LDA X+
        SUB #1
        LMPA
        STA M
        LDA X+
        LMPA
        STA CNT                 ; M and CNT = X's first word
        LDA OPC
        JZ  UNIP3
        LDA Y                   ; two functors: the same?
        XOR M
        JNZ UNIBAD
        LDA Y+1
        XOR CNT
        JNZ UNIBAD
        LDA Y
        XOR #<BIG
        JNZ UNIP2
        LDA Y+1
        XOR #>BIG
        JZ  UNIBIG
UNIP2:  LDA Y+                  ; N = how many arguments. W and X = where they are
        ADD #3
        LMPA
        STA N
        INC W
        JNZ UNIP4
        INC W+1
UNIP4:  INC X
        JNZ UNIARG
        INC X+1
        JMP UNIARG
        LOOSE
UNIP3:  LDA CNT                 ; W is a pair. Is X one?
        JZ  UNIP5
        SUB #$40
        JNC UNIP5
        LDA M
        SHR A
        JC  UNIBAD
UNIP5:  LDM N
        STI #2
        DEC W
        DEC X
; ---- N pairs of arguments are left, at W and X
UNIARG: LDA N
        SUB #1
        JZ  UNIARG2
        STA N                   ; not the last: the others wait
        CALL WPUSH
UNIARG2:
        PEEK Y,W
        LDA Y+1
        JZ  UNIARG3             ; (a variable is its own cell)
        COPY W,Y
UNIARG3:
        PEEK Y,X
        LDA Y+1
        JZ  UNIFY4
        COPY X,Y
UNIFY4: CALL DEREF
        JZ  UNIARGV
        CALL DEREFX
        JZ  UNIARGX
        LDA W
        XOR X
        JNZ UNIARG5
        LDA W+1
        XOR X+1
        JZ  UNIPOP
UNIARG5:
        LDA W+1
        JNN UNIBAD
        LDA X+1
        JNN UNIBAD
        JMP UNIPART
UNIARGV:
        CALL BINDW,UNIPOP
UNIARGX:
        CALL BINDX
UNIPOP: LDA WPB+1               ; (it never took the work stack)
        JZ  UNI9
        CALL WPOP
        JZ  UNI9                ; nothing waits any more: they are equal
        LDA #2
        ADDS W
        JNC UNIPOP1
        INC W+1
UNIPOP1:
        LDA #2
        ADDS X
        JNC UNIARG
        INC X+1
        JMP UNIARG
        LOOSE
UNIBIG: LDM N                   ; two numbers of 32 bits: byte by byte. (W and X point at the byte before the first)
        STI #4
UNIBIG1:
        INC W
        JNZ UNIBIG2
        INC W+1
UNIBIG2:
        INC X
        JNZ UNIBIG3
        INC X+1
UNIBIG3:
        LDA W+
        LMPA
        STA M
        LDA X+
        LMPA
        XOR M
        JNZ UNIBAD
        DEC N
        JNZ UNIBIG1
        JMP UNIPOP
; ---- The work stack lies below the stack, for as long as one routine needs it. WPUSH puts the registers W, X, Y, N and M there, 8 bytes, and WPOP
;      brings them back: A = 0 if there is nothing left. (8 bytes, and it starts at a number that divides by 8: so they are in one page.)
        LOOSE
WPINIT: LDA SP
        AND #$F8
        STA WP
        STA WPB
        LDA SP+1
        STA WP+1
        STA WPB+1
        RET WPINIT
        LOOSE
WPUSH:  LDA WP
        SUB #8
        STA WP
        JNC WPUSH1
        LDA WP+1
        SUB #1
        STA WP+1
        SUB H+1
        SUB #2
        JC  E_ROOM
WPUSH1: LDA WP+1
        LML WP,#>SCR
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        WPUT W
        WPUT W+1
        WPUT X
        WPUT X+1
        WPUT Y
        WPUT Y+1
        WPUT N
        LDA M
        LML WP,#>SCR
        LMH M+
        STA M+
        LDA #-7
        ADDS WP
        RET WPUSH
        LOOSE
WPOP:   LDA LSR                 ; (two rings can keep it busy for ever: so Ctrl-C is looked for here)
        AND #1
        JZ  WPOP1
        CALL POLL
WPOP1:  LDA WP
        XOR WPB
        JNZ WPOP2
        LDA WP+1
        XOR WPB+1
        JZ  WPOP9
WPOP2:  WGET W
        WGET W+1
        WGET X
        WGET X+1
        WGET Y
        WGET Y+1
        WGET N
        WGET M
        JNZ WPOP9
        INC WP+1
        LDA #1
WPOP9:  RET WPOP

        INCLUDE prolog-ops.asm
        INCLUDE prolog-native.asm
        INCLUDE prolog-sums.asm
        INCLUDE prolog-text.asm
        INCLUDE prolog-gc.asm
; The card itself. It asks for no places, so it is behind them, with all that comes after
        INCLUDE ../../shared/folders.asm
        MACRO SDFOLDER
        STI #F_PL
        ENDM
        INCLUDE ../../shared/sd.asm
        INCLUDE prolog-boot.asm
