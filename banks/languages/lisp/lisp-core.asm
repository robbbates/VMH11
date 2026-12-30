; ============================================================
;  The core: what of Lisp is written in the instructions of the list machine: reading, printing, and what else runs seldom.
;  lisp.asm takes this file in, in the middle of power-on: each line here is a byte or a few, stored in RAM from CORE up.
;
;  An instruction is one byte, the place of its handler in the ROM, and then up to three more:
;       a register      the number of its first cell: E, ENV, V, X, Y, Z, W, or one that never
;                       changes: KNIL, KT, KMARK, KQUOTE, KDOT
;       a place to go   one byte: the low byte of its address, less one. It is in the same page:
;                       the assembler stops if it is not. GOFAR and DO have both bytes
;       a number        one byte
;  THE RULE OF THE PAGES: no instruction lies across two pages, and no page is run off the end
;  of. So IP's high byte only ever changes when GOFAR, DO or BACK change it, and the inner loop
;  steps one byte. Each page here starts with AT and PG = HERE, and tools/test_lisp.py checks
;  that none is longer than 256 bytes.
;
;  How the routines work together:
;       V       is where every routine leaves its answer.
;       DO      calls a routine and BACK comes back, by way of the long stack: so a routine may call
;               itself, which the machine's own CALL cannot do.
;       DO WORK works out E among the variables ENV: that is the evaluator, in lisp.asm. It may change every register.
;  The evaluator comes here for the special forms define and pp, with X = the rest of the form, and for the functions print,
;  princ, read and save, with X = the argument. BACK goes back to it.
; ============================================================
        MACRO SET               ; SET d,s: d = s
        STI #@I_SET
        STI #\1
        STI #\2
        ENDM
        MACRO CAR               ; CAR d,s: d = the first half of the list s
        STI #@I_CAR
        STI #\1
        STI #\2
        ENDM
        MACRO CDR               ; CDR d,s: d = its second half
        STI #@I_CDR
        STI #\1
        STI #\2
        ENDM
        MACRO INSIDE            ; INSIDE d,s: d = what the closure s keeps, or the value of the symbol s
        STI #@I_INSIDE
        STI #\1
        STI #\2
        ENDM
        MACRO NEXTX             ; NEXTX: E = the first of the list X, and X = the rest
        STI #@I_NEXTX
        ENDM
        MACRO PUSH              ; PUSH r
        STI #@I_PUSH
        STI #\1
        ENDM
        MACRO POP               ; POP r
        STI #@I_POP
        STI #\1
        ENDM
        MACRO SAVEX             ; SAVEX: PUSH X, PUSH ENV
        STI #@I_SAVEX
        ENDM
        MACRO RESTX             ; RESTX: POP ENV, POP X
        STI #@I_RESTX
        ENDM
        MACRO CONS              ; CONS d,s: d = a new cons of s and d
        STI #@I_CONS
        STI #\1
        STI #\2
        ENDM
        MACRO SETB              ; SETB cell,n: a one-byte cell = n
        STI #@I_SETB
        STI #\1
        STI #\2
        ENDM
        MACRO GO                ; GO a: carry on at a, in this page
        STI #@I_GO
        STI #\1-1-PG
        ENDM
        MACRO GOFAR             ; GOFAR a: carry on at a, anywhere
        STI #@I_GOFAR
        STI #<\1-1
        STI #>\1-1
        ENDM
        MACRO DO                ; DO a: call the routine at a. Its BACK comes back to here, to I_CAME
        STI #@I_DO
        STI #<\1-1
        STI #>\1-1
        STI #@I_CAME
        ENDM
        MACRO BACK              ; BACK: to after the DO that came here
        STI #@I_BACK
        ENDM
        MACRO IFNIL             ; IFNIL r,a: go to a if r is nil
        STI #@I_IFNIL
        STI #\1
        STI #\2-1-PG
        ENDM
        MACRO IFNN              ; IFNN r,a: go to a if r is not nil
        STI #@I_IFNN
        STI #\1
        STI #\2-1-PG
        ENDM
        MACRO IFMARK            ; IFMARK r,a: go to a if r is the mark, or what stands for no value
        STI #@I_IFMARK
        STI #\1
        STI #\2-1-PG
        ENDM
        MACRO IFCONS            ; IFCONS r,a: go to a if r is a cons
        STI #@I_IFCONS
        STI #\1
        STI #\2-1-PG
        ENDM
        MACRO IFATOM            ; IFATOM r,a: go to a if r is anything else
        STI #@I_IFATOM
        STI #\1
        STI #\2-1-PG
        ENDM
        MACRO TYPE              ; TYPE r: CH = what r is: 0 a cons, 1 a symbol, 2 a number, 6 a closure, 10 a macro
        STI #@I_TYPE
        STI #\1
        ENDM
        MACRO IFCH              ; IFCH n,a: go to a if CH is n: a character that was read, or what TYPE found
        STI #@I_IFCH
        STI #\1
        STI #\2-1-PG
        ENDM
        MACRO SAME              ; SAME r,s: are r and s the very same thing?
        STI #@I_SAME
        STI #\1
        STI #\2
        ENDM
        MACRO IFY               ; IFY a: go to a if the last test (SAME, NUMBER) said yes
        STI #@I_IFY
        STI #\1-1-PG
        ENDM
        MACRO IFN               ; IFN a: go to a if it said no
        STI #@I_IFN
        STI #\1-1-PG
        ENDM
        MACRO IFLOAD            ; IFLOAD a: go to a if the text is not coming from the keyboard
        STI #@I_IFLOAD
        STI #\1-1-PG
        ENDM
        MACRO NOTOWN            ; NOTOWN a: go to a unless the person gave the symbol W its value
        STI #@I_NOTOWN
        STI #\1-1-PG
        ENDM
        MACRO SETVAL            ; SETVAL: the symbol X gets the value V, in its own cell
        STI #@I_SETVAL
        ENDM
        MACRO SKIPWS            ; SKIPWS: CH = the next character that is no space and in no comment
        STI #@I_SKIPWS
        ENDM
        MACRO TOKEN             ; TOKEN: the name or string that starts with CH, into TBUF
        STI #@I_TOKEN
        ENDM
        MACRO NUMBER            ; NUMBER: if TBUF is a number, V = it, and the answer is yes
        STI #@I_NUMBER
        ENDM
        MACRO SYMBOL            ; SYMBOL: V = the symbol whose name is in TBUF
        STI #@I_SYMBOL
        ENDM
        MACRO ADDB              ; ADDB cell,n: a one-byte cell = itself + n
        STI #@I_ADDB
        STI #\1
        STI #\2
        ENDM
        MACRO MEASURE           ; MEASURE: from now on what is printed is only counted
        STI #@I_MEASURE
        ENDM
        MACRO FITS              ; FITS a: printing again. Go to a if what was counted fits on this line
        STI #@I_FITS
        STI #\1-1-PG
        ENDM
        MACRO SPACES            ; SPACES: a new line, and IND spaces
        STI #@I_SPACES
        ENDM
        MACRO STEPW             ; STEPW: W = the symbol after the symbol W
        STI #@I_STEPW
        ENDM
        MACRO SAVEOPEN          ; SAVEOPEN: what is printed goes to the file that X names
        STI #@I_SAVEOPEN
        ENDM
        MACRO SAVECLOSE         ; SAVECLOSE: and the file is done
        STI #@I_SAVECLOSE
        ENDM
        MACRO PRATOM            ; PRATOM: print X, a symbol or a number
        STI #@I_PRATOM
        ENDM
        MACRO PRFN              ; PRFN: print (closure or (macro, and X = its parameters and body
        STI #@I_PRFN
        ENDM
        MACRO SAY               ; SAY c: send the character c
        STI #@I_SAY
        STI #\1
        ENDM
        MACRO NEWLINE           ; NEWLINE: CR and LF
        STI #@I_NEWLINE
        ENDM
        MACRO FRESH             ; FRESH: a new line, unless the cursor is at the left edge
        STI #@I_FRESH
        ENDM
        MACRO PRMSG             ; PRMSG: the message of the error that happened
        STI #@I_PRMSG
        ENDM
        MACRO FAIL              ; FAIL m: the error with message m, about the thing in V
        STI #@I_ERRV
        STI #<\1
        ENDM
        MACRO FAIL0             ; FAIL0 m: the error with message m
        STI #@I_ERR
        STI #<\1
        ENDM
        MACRO LAMBDA            ; LAMBDA: V = a closure with X = (parameters . body), which keeps the variables ENV
        STI #@I_LAMBDA
        ENDM
        MACRO EVALUATE          ; EVALUATE: work out E, and BACK from there
        STI #@I_EVAL
        ENDM
        MACRO BODY              ; BODY: work out each form of the list X, and BACK from there with what the last comes to
        STI #@I_PROGN
        ENDM
        MACRO UNPROMPT          ; UNPROMPT: the prompt has read what was typed
        STI #@I_UNPROMPT
        ENDM
        MACRO ISSYM             ; ISSYM r: r must be a symbol
        STI #@I_ISSYM
        STI #\1
        ENDM

; ============================================================
;  Page 1: the prompt, and the special forms that are written here
; ============================================================
        AT   CORE
PG      = HERE
        STI  #$FF               ; (The first byte of a page cannot be reached: a place is kept as its
                                ;   address less one, and IP is stepped within its page. So it is not used.)
; ---- The prompt. Read something, work it out, print what it comes to, for ever.
REPL    = HERE
        SETB PROMPT,1
        DO   READ
        UNPROMPT
        SET  E,V
        SET  ENV,KNIL           ; (typed at the prompt, it is outside every function)
        DO   WORK
        IFLOAD REPL             ; a file being loaded shows nothing
        FRESH
        SETB QF,1
        SET  X,V
        DO   PR
        NEWLINE
        GO   REPL
; ---- An error comes here, with the stack empty.
ERRPT   = HERE
        FRESH
        SAY  '?'
        IFN  ERRPT1             ; (no thing to show)
        SETB QF,1
        SET  X,V
        DO   PR
ERRPT1  = HERE
        PRMSG
        GO   REPL
WORK    = HERE
        EVALUATE

C_DEFINE = HERE                 ; (define name value), or (define (name . parameters) . body)
        NEXTX
        IFCONS E,DEFINE2
        PUSH E
        CAR  E,X
        DO   WORK
        POP  X
DEFINE1 = HERE
        SETVAL
        SET  V,X                ; (what it comes to is the name)
        BACK
DEFINE2 = HERE
        CAR  Z,E
        PUSH Z
        CDR  E,E
        CONS X,E                ; (parameters . body)
        LAMBDA
        POP  X
        GO   DEFINE1
PGEND1  = HERE
        STI  #0                 ; (The 0 is not run. It ends the block: the machine stores a row of bytes
                                ;   from the ROM as one instruction only up to a 0. See docs/instruction-set.md)

; ============================================================
;  Page 2: reading, and printing
; ============================================================
        AT   CORE+$100
PG      = HERE
        STI  #$FF
; ---- READ: V = the next thing in the text. A list is read by reading the things in it, and
;      they wait on the stack, over a mark, until its closing bracket comes.
READ    = HERE
        SKIPWS
READ1   = HERE                  ; (with its first character in CH already)
        IFCH '(',READ4
        IFCH 39,READ3           ; ' : the next thing, in (quote  )
        IFCH ')',READ2
        TOKEN
        NUMBER
        IFY  READ9
        SYMBOL
READ9   = HERE
        BACK
READ2   = HERE
        FAIL0 M_PAREN
READ3   = HERE
        DO   READ
        SET  Y,KNIL
        CONS Y,V
        CONS Y,KQUOTE
        SET  V,Y
        BACK
READ4   = HERE
        ADDB DEPTH,1            ; (the prompt shows how many brackets are open)
        PUSH KMARK
READ5   = HERE
        SKIPWS
        IFCH ')',READ6
        DO   READ1
        PUSH V
        GO   READ5
READ6   = HERE
        ADDB DEPTH,-1
        SET  V,KNIL
READ7   = HERE                  ; off the stack they come, the last first, each onto the front of V
        POP  X
        IFMARK X,READ9
        SAME X,KDOT
        IFY  READ8
        CONS V,X
        GO   READ7
READ8   = HERE                  ; a dot: what came after it is not a list of one thing, but the
        CAR  V,V                ;   second half itself: (a . b)
        GO   READ7
; ---- PR: print X. A list is printed by printing the things in it.
PR      = HERE
        IFCONS X,PR2
        TYPE X
        IFCH 6,PR1
        IFCH 10,PR1
        PRATOM
        BACK
PR1     = HERE                  ; a closure: (closure parameters . body)
        PRFN                    ; (its inside is (parameters variables . body), and the variables are not shown)
        CAR  Y,X
        SAME Y,KDOT
        IFY  PR5                ; (closure): it was made by (lambda), with nothing more
        SAY  ' '
        PUSH X
        SET  X,Y
        DO   PR
        POP  X
        CDR  X,X
        CDR  X,X
        GO   PR4
PR2     = HERE
        CAR  Y,X                ; (quote x) is printed as it is typed: 'x
        SAME Y,KQUOTE
        IFN  PR25
        CDR  Y,X
        IFATOM Y,PR25
        CDR  Z,Y
        IFNN Z,PR25
        SAY  39
        CAR  X,Y
        GO   PR
PR25    = HERE
        SAY  '('
PR3     = HERE
        PUSH X
        CAR  X,X
        DO   PR
        POP  X
        CDR  X,X
PR4     = HERE
        IFNIL X,PR5
        SAY  ' '
        IFCONS X,PR3
        SAY  '.'                ; a second half that is no list: (a . b)
        SAY  ' '
        DO   PR
PR5     = HERE
        SAY  ')'
        BACK
C_PRINT = HERE                  ; (print x): as it would be typed, and a new line
        SETB QF,1
        PUSH X
        DO   PR
        NEWLINE
        POP  V
        BACK
C_PRINC = HERE                  ; (princ x): a string without its quotes, and no new line
        SETB QF,0
        PUSH X
        DO   PR
        POP  V
        BACK
PGEND2  = HERE
        STI  #0

; ============================================================
;  Page 3: the pretty printer, and save
; ============================================================
        AT   CORE+$200
PG      = HERE
        STI  #$FF
C_PP    = HERE                  ; (pp name): the name's definition, as it could be typed
        CAR  W,X
        ISSYM W
        PUSH W
        DO   DEFFORM
        DO   PP
        NEWLINE
        POP  V
        BACK
; ---- DEFFORM: X = the form that would give the symbol W the value it has:
;      (define (name . parameters) . body), (define name (macro parameters . body)), or
;      (define name (quote value)).
DEFFORM = HERE
        INSIDE V,W              ; (a symbol's second half is its value)
        IFMARK V,DEFF4
        TYPE V
        IFCH 6,DEFF2
        IFCH 10,DEFF1
        SET  X,KNIL
        CONS X,V
        CONS X,KQUOTE
        GO   DEFF15
DEFF1   = HERE
        INSIDE X,V
        DO   PARTS
        CONS X,KMACRO
DEFF15  = HERE
        SET  Y,KNIL
        CONS Y,X
        SET  X,Y
        CONS X,W
        GO   DEFF3
DEFF2   = HERE
        INSIDE X,V
        DO   PARTS
        CAR  Y,X
        CDR  X,X
        CONS Y,W
        CONS X,Y
DEFF3   = HERE
        CONS X,KDEFINE
        BACK
PARTS   = HERE                  ; X = (parameters . body), of the inside X, (parameters variables . body)
        CAR  Y,X
        CDR  X,X
        CDR  X,X
        SAME Y,KDOT
        IFY  PARTS1             ; (nothing: see PR1)
        CONS X,Y
PARTS1  = HERE
        BACK
DEFF4   = HERE
        SET  V,W
        FAIL M_UNBOUND
; ---- PP: print X, as PR does if it fits on what is left of the line. If not, and it is a list:
;      its first two things, and then each of the others on a line of its own, two further in.
PP      = HERE
        IFCONS X,PP1
PP9     = HERE
        GOFAR PR
PP1     = HERE
        PUSH X
        MEASURE
        DO   PR
        POP  X
        FITS PP9
        SAY  '('
        DO   PPEL
        IFATOM X,PP5
        SAY  ' '
        DO   PPEL
        ADDB IND,2
PP3     = HERE
        IFATOM X,PP4
        SPACES
        DO   PPEL
        GO   PP3
PP4     = HERE
        ADDB IND,-2
PP5     = HERE
        IFNIL X,PP6
        SAY  ' '
        SAY  '.'
        SAY  ' '
        DO   PR
PP6     = HERE
        SAY  ')'
        BACK
PPEL    = HERE                  ; the first thing of the list X is pretty printed, and X = the rest
        NEXTX
        PUSH X
        SET  X,E
        DO   PP
        POP  X
        BACK
C_SAVE  = HERE                  ; (save "NAME"): every name that the person gave a value goes to
        SAVEOPEN                ;   the file, as pp shows it
        SET  W,KNIL             ; (nil is the first symbol)
SAVE1   = HERE
        SAME W,SYMEND
        IFY  SAVE3
        NOTOWN SAVE2            ; the ROM's own, as the ROM made it
        INSIDE V,W
        IFMARK V,SAVE2          ; no value
        PUSH W
        DO   DEFFORM
        DO   PP
        NEWLINE
        POP  W
SAVE2   = HERE
        STEPW
        GO   SAVE1
SAVE3   = HERE
        SAVECLOSE
        SET  V,KT
        BACK
PGEND3  = HERE
        STI  #0
