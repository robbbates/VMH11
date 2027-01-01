; ============================================================
;  The core: what of Prolog is written in the instructions of prolog-ops.asm. Power-on stores it in RAM from CORE up, each line here a byte or a few.
;
;  Each page starts with AT and PG = HERE. An IF or a GO can only go to a place in its own page: the assembler stops if it is not.
;  A predicate begins at a label P_..., and its frame has been made already. Its arguments are in ARGS. It ends with OK, ANS, FAILS, SOLVE or CALLF.
; ============================================================
; ============================================================
;  Page 0: control
; ============================================================
        AT   CORE
PG = HERE
; ---- short rows for AFTER
ROW_CUTF = HERE                 ; \+: the goal was true, so this fails
        CUTS
ROW_FAIL = HERE
        FAILS
P_CUT   = HERE                  ; ! by way of call
ROW_CUT = HERE                  ; ->: the condition was true, and other ways to it are forgotten
        CUTS
CL_TRUE = HERE                  ; \+: the goal failed, so this is true
        OK
ROW_SOLVE = HERE                ; what is in the slot 0 is called
        DO   SLOT0
        SOLVE
CL_OR   = HERE                  ; ;: coming back, the second goal is called
        ARG2
        SOLVE
CL_TOP  = HERE                  ; nothing is left to come back to
        GOFAR K_TOP
ROW_FOUND = HERE                ; the rest of these are only the way to other pages
        GOFAR FOUND
CL_ALL  = HERE
        GOFAR ALL
CL_CLS  = HERE
        GOFAR CLS
; ---- (A,B)    ! in a goal that is a term goes back to where CUTB says, and nothing here changes that
P_AND   = HERE
        ARG2
        AFTER ROW_SOLVE
        ARG1
        SOLVE
; ---- (C -> T) with no else
P_THEN  = HERE
        MOV  R0,B
        ARG1
        MOV  GOAL,W
        ARG2
        GO   THEN1
; ---- (A ; B), and (C -> T ; B). There is a choice point for B
P_OR    = HERE
        MOV  R0,B
        TRY  CL_OR
        ARG1
        RANK
        IFNE 3,OR1
        YSYM F_THEN,OR2
OR1     = HERE
        SOLVE
OR2     = HERE
        GETS                    ; GOAL = C, W = T
        MOV  GOAL,W
        GETS
THEN1   = HERE                  ; when C is done, first the choice points since R0 go, B with them, and then T is called
        AFTER ROW_SOLVE
        MOV  CUTB,R0
        AFTER ROW_CUT
        MOV  W,GOAL
OPAQUE  = HERE                  ; W is called, and ! in it stays inside
        MOV  CUTB,B
        SOLVE
; ---- \+ G     A choice point that is true, and if G is true that goes, and it fails
P_NOT   = HERE
        MOV  R0,B
        TRY  CL_TRUE
        ARG1
        MOV  GOAL,W
        MOV  CUTB,R0
        AFTER ROW_CUTF
        MOV  W,GOAL
        GO   OPAQUE
; ---- call(G), call(G,X,Y ...): the rest go after G's own arguments. In the meantime they are where the slots were
P_CALL  = HERE
        ARITY
        ADDT -1
        IFNZ CALL1
        ARG1
        GO   OPAQUE
CALL1   = HERE
        PUT  L0                 ; how many there are, and D = how many bytes
        ADDC L0
        PUT  D
        PUT  N
        SETB S,2
        SETB S+1,>ARGS
        SETB Y,0
        SETB Y+1,>SLOTLO
        COPYB
        ARG1
        NATIVE GETGOAL,GETGOAL
        ARITY
        PUT  Y
        ADDC Y
        PUT  Y
        SETB Y+1,>ARGS
        SETB S,0
        SETB S+1,>SLOTLO
        GET  D
        PUT  N
        COPYB
        ARITY
        ADDC L0
        DO   SYMN
        MOV  F,W
        NATIVE POLL,CALLF1
; ---- catch(G,C,R). While G runs there is a choice point, CL_CATCH, and a frame that goes on with ROW_EXIT. throw keeps its term as a row, BALL, looks for the
;      newest such frame, and comes back to the choice point that belongs to it. One that comes back there without a throw finds no BALL
P_CATCH = HERE
        ARG1
CATCH1  = HERE
        MOV  GOAL,W
        MOV  CUTB,B
        TRY  CL_CATCH
        AFTER ROW_EXIT
        MOV  W,GOAL
        GO   OPAQUE
ROW_EXIT = HERE                 ; G is done. Is the newest choice point the one that catch made? Then G has no other answer, and it can go
        MOV  Y,B
        ADDW Y,PREVB-NARGS
        FETCH X,Y
        SAME X,CUTB
        IFNZ EXIT1
        CUTS
EXIT1   = HERE
        OK
CL_CATCH = HERE
        GET  BALL+1
        IFZ  ROW_FAIL
        MOV  X,BALL
        NEWVAR
        MOV  S,W
        MOV  GOAL,W
        BUILD
        MOV  W,GOAL
        ARGX 2
        NATIVE UNIFY,UNIFY
        IFNZ CATCH6
        MOV  X,BALL
        SETB T,FREE_
        DO   SETKIND
        SETB BALL+1,0
        NATIVE DEREF,ARG3
        GO   OPAQUE
CATCH6  = HERE
        GOFAR K_THROW

; ============================================================
;  Page 1: findall, throw, errors, and power-on
; ============================================================
        AT   CORE+$100
PG = HERE
; ---- findall(T,G,L)   What was found has to outlive coming back: so each is kept as a row. RECS is the newest, and each has the one before it in its header, and
;      in the place of the key which findall it belongs to: a throw may leave rows of another one among them. That is known by a block with nothing in it, the mark.
;      Three things share page 0, for AFTER and TRY can only go there
P_FINDALL = HERE
        SETB NEED,6
        SETB M,TEMP_
        DO   ALLOC
        DO   ADDREC
        ADDW Y,2
        STORE Y,ZERO
        NUMX
        MOV  R0,W
        ARG2
        MOV  GOAL,W
        MOV  W,R0               ; the mark takes the place of G in the arguments, which the choice point keeps,
        PUTARG 2
        NEWVAR                  ;   and [Mark|T] is what the frame keeps
        MOV  R2,W
        MOV  Y,W
        MOV  W,R0
        DO   PAIR
        ARGX 1
        STORE Y,X
        TRY  CL_ALL
        MOV  W,R2
        AFTER ROW_FOUND
        MOV  W,GOAL
        GOFAR OPAQUE
FOUND   = HERE                  ; G is true once more
        DO   SLOT0
        RANK
        GETS
        XREF
        MOV  C,X
        MOV  Y,S
        DO   KEEP
        MOV  X,BLK
        DO   ADDREC
        ADDW Y,2
        STORE Y,C
        FAILS
ALL     = HERE                  ; and no more. The list is made from its end. GOAL = what there is of it, HOLE = the mark
        ARG2
        XREF
        MOV  HOLE,X
        SYM  GOAL,S_NIL
ALLF1   = HERE
        MOV  X,RECS
        FETCH2 RECS,X
        SAME X,HOLE
        IFZ  ALLF9
        MOV  C,X
        MOV  Y,X
        ADDW Y,4
        FETCH Q0,Y
        SAME Q0,HOLE
        IFNZ ALLF2
        TOPW
        MOV  S,H                ; a pair: the term goes into its first half, and the list so far into the second
        BUMP2
        STORE H,GOAL
        BUMP2
        MOV  GOAL,W
        BUILD
ALLF2   = HERE
        MOV  X,C
        SETB T,FREE_
        DO   SETKIND
        GO   ALLF1
ALLF9   = HERE
        SETB T,FREE_
        DO   SETKIND
        MOV  W,GOAL
        ANS  3
ADDREC  = HERE                  ; the block X becomes the newest of RECS
        MOV  Y,X
        ADDW Y,2
        STORE Y,RECS
        MOV  RECS,X
        BACK
; ---- throw(T)
P_THROW = HERE
        ARG1
        IFNZ THROW1
        WRONG 1
THROW1  = HERE
        SETB Y,0
        SETB Y+1,>ARGS
        DO   KEEP
        MOV  BALL,BLK
K_THROW = HERE                  ; the frames, from the newest: which one goes on with ROW_EXIT?
        SETB TRSAVE+1,0
        MOV  Y,CONT
THROW2  = HERE
        GET  Y+1
        IFZ  K_TOP              ; (nobody catches it. That can only be while the library is read)
        FETCH X,Y
        IFNE >CORE,THROW3
        GET  X
        IFEQ <ROW_EXIT,THROW4
THROW3  = HERE
        FETCH2 Y,Y
        GO   THROW2
THROW4  = HERE                  ; its CUTB is the choice point before the one that is looked for
        ADDW Y,4
        FETCH W,Y
THROW5  = HERE
        MOV  Y,B
        ADDW Y,PREVB-NARGS
        FETCH X,Y
        SAME X,W
        IFZ  THROW6
        MOV  B,X
        GO   THROW5
THROW6  = HERE
        FAILS
; ---- TOP: everything that was running is forgotten, and $go is called: the dialogue
K_TOP   = HERE
        DO   K_CLEAN
        SYM  F,S_GO
        TRY  CL_TOP
        NATIVE POLL,CALLF1

; ============================================================
;  Page 2: errors, starting afresh, and power-on
; ============================================================
        AT   CORE+$200
PG = HERE
; ---- K_ERR: the error T, about W, while F was called. $err(Code,What,Name,N) in the library makes the term that ISO wants of it, and throws that
ERR0    = HERE                  ; (K_ERR is where there was room: on page 20)
        MOV  R0,W
        GET  TRSAVE+1           ; was a term being made a row? Then its variables are marks still: see WALK
        IFZ  ERR1
        MOV  OLDTR,TRSAVE
        NATIVE UNTRAIL,UNTRAIL
        SETB TRSAVE+1,0
ERR1    = HERE
        GET  D
        IFLT 8,ERR2
        GO   ERR3
ERR2    = HERE                  ; it is not of the right kind, or it is nothing yet?
        MOV  W,R0
        GET  W+1
        IFEQ >ONCE,ERR21        ; (a variable, while a term becomes a row)
        DEREF
        IFNZ ERR3
ERR21   = HERE
        SETB D,1
ERR3    = HERE
        GET  D
        NUMT
        PUTARG 1
        MOV  W,R0
        GET  W+1
        IFNZ ERR4
        SYM  W,S_NIL
ERR4    = HERE
        PUTARG 2
        ARITY
        NUMT
        PUTARG 4
        DO   SYM0
        PUTARG 3
        SETB DECO,0
        SYM  F,F_ERR
        NATIVE POLL,CALLF1
; ---- CLEAN: no choice point, no frame but one that fails, nothing on the heap or on the trail, and no rows that findall or throw left behind
K_CLEAN = HERE
        MOV  SMODE,ZERO         ; (and OUTM)
        MOV  SYSF,ZERO          ; (and STAMP)
        SETB DECO,0
        MOV  B,ZERO
        MOV  CONT,ZERO
        MOV  CUTB,ZERO
        MOV  RECS,ZERO
        MOV  BALL,ZERO
        SETB TRSAVE+1,0
        SYM  TR,S_NIL
        MOV  H,ZERO
        SETB H+1,>HEAP
        MOV  SP,ZERO
        SETB SP+1,>STKTOP
        AFTER ROW_FAIL
        SETB D,DEAD_+TEMP_
        DO   FREE
        SETB GONE,0
; ---- NOLINE: nothing is left of the line: SRC = the last byte of its page, which is always 0
NOLINE  = HERE
        SETB SRC,255
        SETB SRC+1,>LBUF
        MOV  UNG,ZERO           ; (and TUN)
        BACK
; ---- K_RDL: a line from the keyboard into LBUF, shown as it is typed, and SRC at its start. See C_GETCH
K_RDL   = HERE
        GET  PROMPT             ; three prompts of four bytes each
        PUT  D
        ADDC D
        PUT  D
        ADDC D
        ADDT <M_ASK
        NATIVE PSTR,PSTR
        SETB PROMPT,2           ; (a second line of the same thing)
        SETB LI,0
RDL1    = HERE
        NATIVE GETKEY,GETKEY
        PUT  CH
        IFEQ 8,RDLBS            ; Backspace
        IFEQ 127,RDLBS          ; Delete
        IFEQ 10,RDLLF
        IFEQ 13,RDLCR           ; Enter
        IFLT 32,RDL1            ; any other control character: not taken
        GET  LI
        IFEQ 252,RDL1           ; full: no more are taken
        GET  CH
        TO   LI,LBUF
        INCB LI
        GET  CH
        PUTC
        GO   RDL1
RDLBS   = HERE
        GET  LI
        IFZ  RDL1
        DECB LI
        SETB T,<M_BS            ; rub it out on the screen
        NATIVE PSTR,PSTR
        GO   RDL1
RDLLF   = HERE                  ; A line feed ends the line as Enter does, for text that is pasted in.
        GET  LI                 ;   With nothing typed it does nothing: so the one after a CR is passed over
        IFZ  RDL1
RDLCR   = HERE
        SETB T,13
        TO   LI,LBUF
        INCB LI
        GET  ZERO
        TO   LI,LBUF
        SETB SRC,<LBUF
        SETB SRC+1,>LBUF
        SETB T,10
        PUTC
        BACK
SLOT0   = HERE                  ; W = the slot 0: see AFTER
        SETB N,0
        FROM N,SLOTLO
        PUT  W
        FROM N,SLOTHI
        PUT  W+1
        BACK
; ============================================================
;  Page 3: from a term to a row
;
;  WALK goes through N words from Y on, and through everything inside them. It goes twice. The first time (PASS = 0) it only finds the variables: one that comes once becomes
;  the word ONCE, and one that comes again MULTI. The second time it writes the row, and there a variable gets the number of its slot,
;  $3E00 and that, when it comes for the first time. The trail makes them variables again at the end.
; ============================================================
ONCE    = $3F00
MULTI   = $3F01
MARKS   = $3E                   ; an atom's high byte is less than this, and a number's $40 or more
        AT   CORE+$300
PG = HERE
WALK    = HERE
        NATIVE WPINIT,WPINIT
        SETB CNT,0              ; how many DOWNs are open
WALK1   = HERE
        GET  N
        IFZ  WALK99
WALK2   = HERE
        GET  PASS               ; before every word: is the row's page nearly full?
        IFZ  WALK21
        DO   PIECE
WALK21  = HERE
        MOV  X,Y                ; X = the word's own address, for a variable
        ADDW Y,2
        DECB N
WALK3   = HERE
        FETCH W,X
        IFZ  WALKV
        IFNEG WALK4
        IFLT MARKS,WALKC        ; an atom,
        IFLT $40,WALKM          ;   a variable that has been seen,
WALKC   = HERE                  ;   or a small number
        ROWI I_CONST
        ROWW W
        GO   WALK8
WALK4   = HERE
        GET  W
        IFODD WALKP
        MOV  X,W                ; another cell: look there
        GO   WALK3
WALKV   = HERE                  ; a new variable
        NATIVE TRAILIT,TRAILIT
        SETB W,<ONCE
        SETB W+1,>ONCE
WALKV1  = HERE
        STORE X,W
        GO   WALK8
WALKM   = HERE
        GET  PASS
        IFNZ WALKM1
        SETB W,<MULTI
        GO   WALKV1
WALKM1  = HERE
        GET  W+1
        IFEQ MARKS,WALKM3
        GET  W
        IFNZ WALKM2
        ROWI I_VOID
        GO   WALK8
WALKM2  = HERE                  ; its first time in the row
        GET  NV
        PUT  W
        IFEQ 120,WALKE
        SETB W+1,MARKS
        STORE X,W
        INCB NV
        ROWI I_FIRST
        GO   WALKM4
WALKM3  = HERE
        ROWI I_AGAIN
WALKM4  = HERE
        GET  W
        ROWT
        GO   WALK8
WALKP   = HERE                  ; something with parts. Q0 = the next word after it, and R0 = its first word
        MOV  Q0,Y
        NATIVE FIRSTW_,FIRSTW_
        PUT  OPC
        MOV  R0,Y
        MOV  Y,Q0
        IFZ  WALKP1
        GET  R0
        IFNE <BIG,WALKP1
        GET  R0+1
        IFEQ >BIG,WALKB
WALKP1  = HERE
        GET  N
        IFZ  WALKP2
        ROWI I_DOWN             ; not the last one: come back afterwards
        INCB CNT
        IFZ  WALKE
        NATIVE WPUSH,WPUSH
WALKP2  = HERE
        GET  OPC
        IFZ  WALKL
        ROWI I_STRUCT
        ROWW R0
        BYTE R0,3               ; N = how many arguments, and Y = the first
        PUT  N
        MOV  Y,W
        ADDW Y,1
        GO   WALK2
WALKL   = HERE
        ROWI I_LIST
        MOV  Y,W
        ADDW Y,-1
        SETB N,2
        GO   WALK2
WALKB   = HERE
        ROWI I_BIG
        ADDW W,1
        FETCH X,W
        ROWW X
        ADDW W,2
        FETCH X,W
        ROWW X
WALK8   = HERE
        GET  N
        IFNZ WALK2
        NATIVE WPOP,WPOP
        IFZ  WALK99
        DECB CNT
        ROWI I_UP
        GO   WALK2
WALK99  = HERE
        BACK
WALKE   = HERE                  ; too many variables, or too deep
        WRONG 12

P_TOATOM = HERE
        DO   LISTTB
        DO   NAMED
        ANS  2
; ============================================================
;  Page 4: rows become blocks
; ============================================================
        AT   CORE+$400
PG = HERE
; ---- PIECE: if the row's page is nearly full, this piece is stored, and the row goes on in another
PIECE   = HERE
        GET  RP
        IFLT 232,PIECE9
        IFODD PIECE1            ; the last thing in it is GO. Its two bytes have to be the block's last two: so the length has to be even
        ROWI I_NOP
PIECE1  = HERE
        ROWI I_GO
        ROWT
        ROWT
        MOV  Q2,Y
        GET  N
        PUT  L0
        SETB M,TEMP_+MORE
        DO   STOREROW
        MOV  PATCH,X            ; that is where the next piece's address goes
        GET  NEED
        ADDT -2
        ADDWT PATCH
        MOV  Y,Q2
        GET  L0
        PUT  N
PIECE9  = HERE
        BACK
; ---- STOREROW: the row in ROWB becomes a block of the kind M: X
STOREROW = HERE
        GET  RP
        ADDC KHDR
        PUT  NEED
        DO   ALLOC
        MOV  Y,X
        GET  KHDR
        ADDWT Y
        MOV  W,Y                ; W = its row
        SETB S,0
        SETB S+1,>ROWB
        GET  RP
        PUT  N
        COPYB
        GET  KHDR
        IFEQ 2,STORE2
        MOV  BLK,X              ; the first piece: its header has the next clause, none yet, and the key
        MOV  Y,X
        ADDW Y,2
        STORE Y,ZERO
        ADDW Y,2
        STORE Y,RKEY
        GO   STORE3
STORE2  = HERE
        STORE PATCH,W           ; a later one: the piece before gets its address
STORE3  = HERE
        SETB RP,0
        SETB KHDR,2
        BACK
; ---- KEEP: the word at Y becomes a row that BUILD can make a term of again: BLK
KEEP    = HERE
        MOV  REST,Y
        DO   STARTROW
        MOV  Y,REST
        SETB N,1
        DO   WALK
        ROWI I_STOP
ENDROW  = HERE                  ; the row is done, and the variables are variables again
        SETB M,TEMP_
        DO   STOREROW
        MOV  OLDTR,TRSAVE
        NATIVE UNTRAIL,UNTRAIL
        SETB TRSAVE+1,0
        MOV  H,HSAVE
        BACK
STARTROW = HERE                 ; Y = the address of the word that becomes a row. First its variables are found
        MOV  TRSAVE,TR
        MOV  HSAVE,H
        SETB PASS,0
        SETB N,1
        DO   WALK
        INCB PASS
        MOV  RP,ZERO            ; (and NV)
        MOV  RKEY,ZERO
        SETB KHDR,6
        BACK
; ---- KEYW: RKEY = the key of the term W: the constant itself, the functor, F_DOT for a pair, and as it was for a variable
KEYW    = HERE
        DEREF
        IFZ  KEYW9
        IFNEG KEYW2
        IFLT MARKS,KEYW1
        IFLT $40,KEYW9          ; (a variable, while a term becomes a row)
KEYW1   = HERE
        MOV  RKEY,W
KEYW9   = HERE
        BACK
KEYW2   = HERE
        NATIVE FIRSTW_,FIRSTW_
        IFNZ KEYW3
        SYM  Y,F_DOT
KEYW3   = HERE
        MOV  RKEY,Y
        BACK
; ---- SETKIND: the block X, and all the pieces that belong to it, are of the kind T now. Later pieces of a clause are PART_
SETKIND = HERE
        PUT  D
SETK1   = HERE
        BYTE X,1
        ANDT MORE
        PUT  N
        GET  D
        IFZ  SETK2              ; (what is free has no pieces)
        ADDC N
SETK2   = HERE
        SETBYTE X,1
        GET  N
        IFZ  SETK9
        GET  D
        IFZ  SETK3
        ANDT DEAD_
        ADDT PART_
        PUT  D
SETK3   = HERE
        DO   NEXTP
        GO   SETK1
SETK9   = HERE
        BACK
NEXTP   = HERE                  ; X = the piece after the piece X. That one's last two bytes have the address of its row
        BYTE X,0
        ADDT -2
        MOV  Y,X
        ADDWT Y
        FETCH X,Y
        ADDW X,-2
        BACK

; ============================================================
;  Page 5: from a term to a clause
; ============================================================
        AT   CORE+$500
PG = HERE
; ---- CLAUSE: the clause that is the word at Y becomes a row: BLK. F = its predicate
;      REST and GOAL are addresses of words, and not the words: a variable may be at home there.
CLAUSE  = HERE
        MOV  REST,Y
        DO   STARTROW
        MOV  W,REST
        SETB REST+1,0           ; (0: it has no body)
        RANK
        IFNE 3,CLAUSE2
        YSYM F_IF,CLAUSE1
        GO   CLAUSE2
CLAUSE1 = HERE                  ; Head :- Body
        MOV  REST,S
        ADDW REST,2
        GETS
CLAUSE2 = HERE
        FUNCT                   ; F = the head's functor, Y its first argument and N how many
        MOV  F,GOAL
        GET  N
        IFZ  CLAUSE3
        PUT  L0
        MOV  GOAL,Y
        MOV  W,Y
        DO   KEYW
        MOV  Y,GOAL
        GET  L0
        PUT  N
CLAUSE3 = HERE
        DO   WALK
        GET  REST+1
        IFZ  CLAUSE8
        MOV  W,REST
        DEREF
        WSYM S_TRUE,CLAUSE8     ; a body that is only true is none
        ROWI I_NECK
CLAUSE4 = HERE                  ; one goal after the other. L2 is 0 while there is another one
        DO   PIECE
        MOV  GOAL,REST
        SETB L2,1
        MOV  W,REST
        RANK
        IFNE 3,CLAUSE6
        YSYM F_AND,CLAUSE5
        GO   CLAUSE6
CLAUSE5 = HERE                  ; Goal, Rest
        SETB L2,0
        MOV  GOAL,S
        MOV  REST,S
        ADDW REST,2
        MOV  W,GOAL
        DEREF
CLAUSE6 = HERE
        GET  W+1
        IFLT MARKS,CLAUSE61
        IFLT $40,CLAUSE7        ; a variable
CLAUSE61 = HERE
        WSYM S_CUT,CLAUSE75
        FUNCT
        DO   WALK
        GO   CLAUSE71
CLAUSE7 = HERE                  ; X alone is call(X)
        MOV  Y,GOAL
        SETB N,1
        DO   WALK
        SYM  GOAL,F_CALL1
CLAUSE71 = HERE
        GET  L2
        IFNZ CLAUSE73
        ROWI I_CALL
        GET  NV
        ROWT
        ROWW GOAL
        GO   CLAUSE4
CLAUSE73 = HERE
        ROWI I_EXEC
        ROWW GOAL
        GOFAR ENDROW
CLAUSE75 = HERE
        ROWI I_CUT
        GET  L2
        IFZ  CLAUSE4
CLAUSE8 = HERE
        ROWI I_PROCEED
        GOFAR ENDROW
; ---- $dyn(Name,N): Name/N is a predicate, though it may have no clauses
P_DYN   = HERE
        ARG1
        ISATOM
        MOV  F,W
        ARG2
        INT8
        DO   SYMN
        MOV  F,W
        DO   MAYCHG
        OK

; ---- $op(P,T,Name): Name becomes an operator. P = how loosely it binds, 0 to 1200, and 0 takes it away
P_OP    = HERE
        NATIVE DEREF,ARG3
        ISATOM
        MOV  TV,W
        ARG2
        GET  W
        PUT  OPT
        ARG1
        VALUE
        GET  R1
        ADDC OPT
        PUT  R1
        DO   SETOP
        OK

SYM0    = HERE                  ; W = the symbol that has the name of F, but no arguments,
        SETB T,0
SYMN    = HERE                  ;   or T of them
        PUT  AR
        DO   NAMEF
        GOFAR FINDFN
NAMEF   = HERE                  ; NP = the name of F
        MOV  NP,F
        GET  NP
        ANDT $FE
        PUT  NP
        FETCH2 NP,NP
        BACK
; ============================================================
;  Page 6: predicates that change
; ============================================================
        AT   CORE+$600
PG = HERE
P_ASSERTA = HERE                ; asserta(C)
        SETB L3,1
        GO   ASSERT
P_ASSERTZ = HERE                ; assertz(C)
        SETB L3,0
ASSERT  = HERE
        GET  GONE               ; now and then what was retracted is given back
        IFLT 64,ASSERT1
        DO   SWEEP
ASSERT1 = HERE
        SETB Y,0
        SETB Y+1,>ARGS
        DO   CLAUSE
        DO   ADDCL
        OK
; ---- ADDCL: the row BLK becomes a clause of F: the last, or the first if L3 is 1.
;      A record says what a predicate is: the first clause, the last one, $80 if it is the library's, and in which file it was. The symbol has its address
ADDCL   = HERE
        DO   MAYCHG             ; Y = its record
        GET  STAMP              ; Is this the first clause of it in this file? Then the ones that there were go: so a file can be
        IFZ  ADDCL1             ;   read again after a change
        BYTE Y,5
        SUBC STAMP
        IFZ  ADDCL1
        DO   WIPE
        GET  STAMP
        SETBYTE Y,5
ADDCL1  = HERE
        MOV  GOAL,Y
        MOV  X,BLK
        SETB T,CLAUSE_
        DO   SETKIND
        MOV  Y,GOAL
        FETCH X,Y
        IFZ  ADDCL3
        GET  L3
        IFNZ ADDCL2
        ADDW Y,2                ; after the last one
        FETCH X,Y
        ADDW X,2
        STORE X,BLK
        STORE Y,BLK
        BACK
ADDCL2  = HERE                  ; before the first one
        MOV  Q0,BLK
        ADDW Q0,2
        STORE Q0,X
        STORE Y,BLK
        BACK
ADDCL3  = HERE                  ; it is the only one
        STORE Y,BLK
        ADDW Y,2
        STORE Y,BLK
        BACK
; ---- MAYCHG: Y = the record of F, a new one if it has none. An error if F is built in. A predicate of the library may be made anew, unless
;      its name starts with a $: the library counts on those
MAYCHG  = HERE
        PLACEOF
        IFEQ @P_USER,MAYC2
        IFNE @P_UNDEF,MAYC9
        SETB NEED,8             ; a new one
        SETB M,PRED_
        DO   ALLOC
        MOV  Y,X
        ADDW Y,6
        STORE Y,SYSF
        ADDW Y,-2
        STORE Y,ZERO
        ADDW Y,-2
        STORE Y,ZERO
        MOV  X,F                ; and the symbol knows it
        GET  X
        ANDT $F8
        ADDT 6
        PUT  X
        STORE X,Y
        ADDW X,-1
        SETB T,@P_USER
        SETBYTE X,0
        BACK
MAYC2   = HERE
        RECORD
        GET  SYSF
        IFNZ MAYC3
        BYTE Y,4
        IFPOS MAYC3
        DO   NAMEF              ; the library's. What does its name start with?
        BYTE NP,1
        IFEQ '$',MAYC9
        DO   WIPE
        GET  ZERO
        SETBYTE Y,4
MAYC3   = HERE
        BACK
MAYC9   = HERE
        WRONG 10
; ---- WIPE: all clauses of the record Y go
WIPE    = HERE
        MOV  Q2,Y
        FETCH X,Y
WIPE1   = HERE
        GET  X+1
        IFZ  WIPE2
        FETCH2 W,X
        DO   KILL
        MOV  X,W
        GO   WIPE1
WIPE2   = HERE
        MOV  Y,Q2
        STORE Y,ZERO
        BACK
; ---- KILL: the clause X is dead. Its key is made $FF.., which fits nothing. It keeps its room until SWEEP finds that nobody looks at it
KILL    = HERE
        SETB T,$FF
        SETBYTE X,5
        SETB T,CLAUSE_+DEAD_
        DO   SETKIND
        INCB GONE
        IFNZ KILL1
        DECB GONE
KILL1   = HERE
        BACK
; ============================================================
;  Page 7: looking at clauses, and giving room back
; ============================================================
        AT   CORE+$700
PG = HERE
; ---- $cl(H,B,R,0): H and B are the clause R, one after the other. R is half its address, for a number has only 14 bits.
;      Coming back, the last argument is the last clause that there was at the beginning, for later ones do not count, and the next one is in LAST: so SWEEP sees it
CLS     = HERE
P_CL    = HERE
        ARG1
        FUNCT                   ; GOAL, N and Y
        MOV  S,Y
        MOV  Q0,F
        MOV  F,GOAL
        PLACEOF
        IFNE @P_USER,CLS9
        RECORD
        MOV  F,Q0
        MOV  HOLE,Y
        MOV  RKEY,ZERO
        GET  N
        IFZ  CLS1
        GETS
        DO   KEYW
CLS1    = HERE
        MOV  KEY,RKEY
        NATIVE DEREF,ARG4
        XREF
        GET  X+1
        IFZ  CLS11
        MOV  R0,LAST
        MOV  LAST,X
        MOV  X,R0
        GO   CLS2
CLS11   = HERE
        FETCH2 LAST,HOLE
        FETCH X,HOLE
        IFZ  CLS9
        NATIVE FINDC,FIND1
        IFZ  CLS9
CLS2    = HERE
        MOV  C,X
        NATIVE FINDC,FINDC
        IFZ  CLS3
        MOV  R0,X
        MOV  X,LAST
        NUMX
        PUTARG 4
        MOV  LAST,R0
        TRY  CL_CLS
CLS3    = HERE
        MOV  X,C
        NUMX
        IS   3
        ARG2                    ; the head is run as if it were called, and the body is built, and not run: see K_DNECK
        MOV  BODY,W
        ARG1
        NATIVE GETGOAL,GETGOAL
        SETB DECO,1
        NATIVE POLL,RUN
CLS9    = HERE
        FAILS
; ---- $erase(H,R): the clause R of H's predicate is retracted
P_ERASE = HERE
        ARG2
        XREF
        MOV  C,X
        ARG1
        FUNCT
        MOV  F,GOAL
        RECORD
        ADDW Y,-2               ; (the record has the first clause where a clause, 2 bytes earlier, has the next one: so it can count as one)
        MOV  X,Y
ERASE1  = HERE
        FETCH2 W,X
        IFZ  CLS9               ; it is gone already
        SAME W,C
        IFZ  ERASE2
        MOV  X,W
        GO   ERASE1
ERASE2  = HERE
        FETCH2 Q0,C             ; the one before it points past it
        MOV  W,X
        ADDW W,2
        STORE W,Q0
        GET  Q0+1
        IFNZ ERASE3
        ADDW Y,4                ; it was the last: now the one before is
        STORE Y,X
ERASE3  = HERE
        MOV  X,C
        DO   KILL
        OK
; ---- SWEEP: the clauses that were retracted are given back, but not those that somebody may still look at: a choice point, or
;      a frame. Whatever is dead in a page that one of those points into stays for now, with what it leads to
SWEEP   = HERE
        SETB PASS,2
        DO   ROOTS
        SETB GONE,0
        SETB D,DEAD_
        GOFAR FREE

P_NEXT  = HERE                  ; $next(I,J,Name,N): the next predicate of the person's own after the symbol I (a number: 0 to begin with) is J, Name/N
        ARG1
        XREF
        GET  X+1
        IFNZ NEXT1
        SETB X+1,>SYMS          ; (the first one of all is [], and that is none)
NEXT1   = HERE
        ADDW X,8
        LESSW X,SYMEND
        IFZ  CLS9
        BYTE X,5
        IFNE @P_USER,NEXT1
        MOV  F,X
        RECORD
        BYTE Y,4
        IFNZ NEXT1              ; (the library's)
        BYTE X,4
        NUMT
        IS   4
        MOV  X,F
        NUMX
        IS   2
        DO   SYM0
        ANS  3
; ============================================================
;  Page 8: names and tokens
; ============================================================
        AT   CORE+$800
PG = HERE
; ---- PIN: every dead clause in the page T is needed still, with its pieces, and with the clauses that come after it
PIN     = HERE
        IFLT DBTOP,PIN1         ; (rows of the core never go)
        BACK
PIN1    = HERE
        PUT  X+1
        SETB X,0
PIN2    = HERE
        MOV  R0,X
PIN3    = HERE
        MOV  R2,X
PIN4    = HERE
        BYTE X,1
        PUT  M
        ANDT DEAD_+PIN_
        IFNE DEAD_,PIN6
        GET  M
        ADDT PIN_
        SETBYTE X,1
        GET  M
        IFODD PIN5
        GO   PIN6
PIN5    = HERE
        DO   NEXTP
        GO   PIN4
PIN6    = HERE
        MOV  X,R2               ; the first piece again. Is the clause after it dead too?
        BYTE X,1
        IFLT DEAD_+PIN_,PIN7
        ANDT CLAUSE_
        IFZ  PIN7
        FETCH2 X,X
        IFZ  PIN7
        BYTE X,1
        ANDT DEAD_+PIN_
        IFEQ DEAD_,PIN3
PIN7    = HERE
        MOV  X,R0
        BYTE X,0
        ADDC X
        PUT  X
        IFNZ PIN2
        BACK
; ---- INTERN: W = the atom whose name is in TBUF. INTERA: the symbol with that name and AR arguments. NAMED: its letters end before byte D
NAMED   = HERE
        GET  D
        ADDT -1
        SETB N,0
        TO   N,TBUF
INTERN  = HERE
        SETB AR,0
INTERA  = HERE
        NATIVE FINDNM,FINDNM
        IFZ  INTER1
        NATIVE FINDFS,FINDF1    ; there is a symbol with this name: X. The others that have it come after that one in the chain
        GO   FINDFN0
INTER1  = HERE
        FROM N,TBUF             ; a new name: a block with the chain, the length and the letters. (N is 0 now)
        ADDT 4
        PUT  NEED
        IFLT 4,FNLONG
        ADDT -3
        PUT  D
        SETB M,NAME_
        DO   ALLOC
        MOV  Y,X
        ADDW Y,2
        GET  HASH
        SETBYTE Y,0
        ADDW Y,1
        MOV  NP,Y
        SETB S,0
        SETB S+1,>TBUF
        GET  D
        PUT  N
        COPYB
; ---- FINDFN: W = the symbol with the name NP and AR arguments
FINDFN  = HERE
        NATIVE FINDFS,FINDFS
FINDFN0 = HERE
        IFZ  FINDFN1
        BACK
FINDFN1 = HERE
        GET  AR                 ; a new one. (More than 119 arguments would not fit into a choice point)
        IFLT 120,FINDFN2
FNLONG  = HERE
        WRONG 13
FNROOM  = HERE
        NATIVE POLL,E_ROOM
FINDFN2 = HERE
        GET  SYMEND+1
        IFEQ MARKS,FNROOM
        SUBC DBLOW
        IFZ  FNROOM
        MOV  Y,SYMEND           ; the chain starts with it now, and it leads to the one that was the first
        SETB X+1,0
        GET  HASH
        PUT  X
        FETCH Q0,X
        STORE X,Y
        STORE Y,Q0
        ADDW Y,2
        STORE Y,NP
        ADDW Y,2
        GET  AR
        SETBYTE Y,0
        SYM  S,F_CALL1+4        ; its last three bytes are those of call/1 if it is another call, and else those of []
        SYM  Q2,F_CALL1+1       ; (where call/1 has its name)
        FETCH Q0,Q2
        SAME Q0,NP
        IFZ  FINDFN3
        SYM  S,S_NIL+5
FINDFN3 = HERE
        ADDW Y,1
        SETB N,3
        COPYB
        ADDW SYMEND,8
        GO   FINDFN

ADDCH   = HERE                  ; CH goes into TBUF
        GET  CH
        TO   D,TBUF
        INCB D
        IFZ  ADDCH1
        BACK
ADDCH1  = HERE
        WRONG 13
; ============================================================
;  Page 9: TOKEN: the next word of the text: TK says what it is, and TV has it
;
;       T_END     . and then a space or the end of the line
;       T_ATOM    TV = the atom. FNCT is on if a ( follows at once: that is taken too
;       T_TERM    TV = a variable, a number or a text: whatever is a term by itself
;       T_PUNCT   TV = the character: one of ( ) [ ] { } , |
;       T_EOF     the text is at its end
; ============================================================
T_END   = 0
T_ATOM  = 1
T_TERM  = 2
T_PUNCT = 3
T_EOF   = 4
        AT   CORE+$900
PG = HERE
TOKEN   = HERE
        GET  TUN                ; was one given back?
        IFZ  TOKEN1
        SETB TUN,0
        GO   TOKRET
TOKEN1  = HERE
        GETCH
        IFZ  TOKEOF
        IFLT 33,TOKEN1
        KIND
        SETB D,1                ; (where a name goes in TBUF)
        IFEQ CK_LOW,TOKLOW
        IFEQ CK_UP,TOKUP
        IFEQ CK_DIGIT,TOKNUM
        IFEQ CK_SYM,TOKSYM
        GET  CH                 ; those that stand alone
        PUT  TV
        IFEQ '%',TOKPER
        IFEQ QUOTE_,TOKQ
        IFEQ '"',TOKSTR
        IFEQ '!',TOKONE
        IFEQ 59,TOKONE          ; (;)
        SETB TK,T_PUNCT
        GO   TOKRET
TOKPER  = HERE                  ; % and the rest of the line
        GETCH
        IFEQ 13,TOKEN1
        IFEQ 10,TOKEN1
        IFNZ TOKPER
TOKEOF  = HERE
        SETB TK,T_EOF
TOKRET  = HERE
        GET  TK
        BACK
TOKONE  = HERE                  ; ! and ; are names by themselves
        DO   ADDCH
        GO   TOKATM
TOKQ    = HERE                  ; a name in quotes
        SETB QEND,QUOTE_
TOKQ1   = HERE
        DO   QCHAR
        IFZ  TOKATM
        GET  QCH
        PUT  CH
        DO   ADDCH
        GO   TOKQ1
TOKLOW  = HERE
        NATIVE WORD_,WORD_
TOKATM  = HERE                  ; a name
        DO   NAMED
        MOV  TV,W
        SETB FNCT,0
        SETB TK,T_ATOM
        GETCH
        IFEQ '(',TOKAT1
        PUT  UNG
        GO   TOKRET
TOKAT1  = HERE
        INCB FNCT
        GO   TOKRET
TOKSYM  = HERE                  ; signs. /* is a comment, and a . with nothing after it is the end
        GET  CH
        PUT  QCH
TOKSY1  = HERE
        DO   ADDCH
        GETCH
        KIND
        IFNE CK_SYM,TOKSY2
        GET  D
        IFNE 2,TOKSY1
        GET  QCH
        IFNE '/',TOKSY1
        GET  CH
        IFNE '*',TOKSY1
        GETCH
TOKCOM  = HERE                  ; a comment: up to */
        IFZ  TOKEOF
        IFEQ '*',TOKCO1
        GETCH
        GO   TOKCOM
TOKCO1  = HERE
        GETCH
        IFEQ '/',TOKEN1
        GO   TOKCOM
TOKSY2  = HERE
        GET  CH
        PUT  UNG
        GET  D
        IFNE 2,TOKATM
        GET  QCH
        IFNE '.',TOKATM
        GET  CH
        IFLT 33,TOKDOT
        IFNE '%',TOKATM
TOKDOT  = HERE
        SETB TK,T_END
        GO   TOKRET
TOKSTR  = HERE
        GOFAR TOKST
TOKNUM  = HERE                  ; a number. 0'a is the number of the character a
        GET  CH
        IFNE '0',TOKNU1
        GETCH
        IFEQ QUOTE_,TOKNU2
        PUT  UNG
        SETB CH,'0'
TOKNU1  = HERE
        DO   NUMBER
        MKNUM
        GO   TOKTRM
TOKNU2  = HERE
        SETB QEND,QUOTE_
        DO   QCHAR
        IFNZ TOKNU3
        SETB QCH,QUOTE_         ; (0'' is accepted for 0''')
TOKNU3  = HERE
        GET  QCH
        NUMT
TOKTRM  = HERE
        MOV  TV,W
        SETB TK,T_TERM
        GO   TOKRET
TOKUP   = HERE
        NATIVE WORD_,WORD_
        GOFAR TOKVAR

; ============================================================
;  Page 10: texts in quotes, numbers and variables
; ============================================================
        AT   CORE+$A00
PG = HERE
TOKST   = HERE                  ; a text in double quotes: the list of its characters, as numbers
        SETB QEND,'"'
        NEWVAR
        MOV  TV,W
        MOV  GOAL,W
TOKST1  = HERE
        DO   QCHAR
        IFZ  TOKST2
        GET  QCH
        NUMT
        MOV  Y,GOAL
        DO   PAIR
        MOV  GOAL,Y
        GO   TOKST1
TOKST2  = HERE
        SYM  W,S_NIL
        STORE GOAL,W
        MOV  W,TV
        DEREF
        GOFAR TOKTRM
; ---- QCHAR: QCH = the next character of what is in quotes. T = 0: it is at its end. QEND is the quote mark: two of them are one that belongs to the text
QCHAR   = HERE
        GETCH
        IFLT 14,QCHARE          ; (a quote mark that was forgotten costs one clause, and not all that follows)
        SUBC QEND
        IFZ  QCHAR3
        GET  CH
        IFEQ 92,QCHAR4
QCHAR1  = HERE
        GET  CH
QCHAR2  = HERE
        PUT  QCH
        GET  QEND               ; (not 0)
        BACK
QCHAR3  = HERE
        GETCH
        SUBC QEND
        IFZ  QCHAR1
        DO   NUMB9
        GET  ZERO
        BACK
QCHARE  = HERE
        SYNTAX 24
QCHAR4  = HERE                  ; \ and a character
        GETCH
        IFLT 14,QCHAR7          ; at the end of a line: the text goes on in the next one
        SETB RADIX,8
        ADDT -'0'
        IFLT 8,QCHAR6
        IFEQ 'x'-'0',QCHAR5
        SETB N,<ESCS-2          ; one letter: it is looked for in the table ESCS
QCHAR41 = HERE
        INCB N
        INCB N
        FROM N,ESCS
        IFZ  QCHAR1             ; (any other stands for itself)
        SUBC CH
        IFNZ QCHAR41
        INCB N
        FROM N,ESCS
        GO   QCHAR2
QCHAR5  = HERE                  ; \x41\ or \101\: the character's number
        GETCH
        SETB RADIX,16
QCHAR6  = HERE
        DO   NUMB
        GETCH                   ; (the \ after it)
        GET  R0
        GO   QCHAR2
QCHAR7  = HERE
        IFNE 13,QCHAR
        GETCH                   ; (CR and LF are one end of a line)
        IFEQ 10,QCHAR
        PUT  UNG
        GO   QCHAR
; ---- NUMBER: R0 to R3 = the number that starts with the digit CH. It ends before the first character that is no digit, which is given back
NUMBER  = HERE
        SETB RADIX,10
NUMB    = HERE
        MOV  R0,ZERO
        MOV  R2,ZERO
NUMB1   = HERE
        GET  CH
        ADDT -'0'
        IFLT 10,NUMB4
        GET  RADIX              ; no digit. (After 0x, letters are)
        IFEQ 16,NUMB3
NUMB2   = HERE
        GET  CH                 ; 0x starts a number in sixteens
        IFNE 'x',NUMB9
        SAME R0,ZERO
        IFNZ NUMB9
        SETB RADIX,16
        GETCH
        GO   NUMB1
NUMB3   = HERE
        GET  CH
        ANDT $DF
        ADDT -55                ; (A is 10)
        IFLT 10,NUMB9
        IFLT 16,NUMB4
NUMB9   = HERE
        GET  CH
        PUT  UNG
        BACK
NUMB4   = HERE
        DO   DIGIT
        GETCH
        GO   NUMB1

READ    = HERE
        NATIVE WPINIT,WPINIT
        SETB TUN,0
        SETB EMSG,0
        NEWVAR
        MOV  VARL,W
        MOV  VHOLE,W
        DO   TOKEN
        IFNE T_EOF,READ1
        SYM  RES,S_EOF
        GOFAR READ2
READ1   = HERE
        MOV  ELINE,LINE
        INCB TUN                ; (it was 0)
        SETB M,K_END-PGB
        GOFAR PUSH12
KEND    = HERE                  ; after the whole term comes the .
        DO   TOKEN
        IFZ  READ2
        SYNTAX 22
READ2   = HERE
        SYM  W,S_NIL
        STORE VHOLE,W
        MOV  W,RES
        BACK

; ============================================================
;  Page 11: READ: W = the next term of the text, and VARL the list of its variables: [Name = Var, ...]
;
;  PARSE reads a term that binds no looser than MAXP. It starts with LEFT, and as long as operators come that fit, LEFT becomes
;  the first part of something bigger. Where there is a term inside the term, everything about the outer one waits on the work stack: LEFT, MAXP, ATOM
;  and OPR, and M: where in this page it goes on when the inner one is done, which is then RES. So brackets may be as deep as there is memory.
; ============================================================
        AT   CORE+$B00
PG = HERE
PGB = HERE
PUSH12  = HERE
        DO   WAITP
        SETB MAXP,<1200
        SETB MAXP+1,>1200
PARSE   = HERE
        DO   TOKEN
        IFEQ T_TERM,PTERM
        IFNE T_ATOM,PARSE1
        GOFAR PATOM
PARSE1  = HERE
        SETB M,K_PAR-PG
        IFNE T_PUNCT,PARSEE
        GET  TV                 ; a bracket
        IFEQ '(',PUSH12
        IFEQ '[',PLST
        IFNE '{',PARSEE
        DO   PUNCT
        IFEQ '}',PCUR
        INCB TUN                ; (it was 0)
        SETB M,K_CUR-PG
        GO   PUSH12
PARSEE  = HERE
        SYNTAX 21
PCUR    = HERE                  ; {} is an atom,
        SYM  TV,S_CURLY
PTERM   = HERE
        MOV  LEFT,TV
PLAIN   = HERE
        MOV  LPR,ZERO
        GOFAR INFIX
PLST    = HERE
        DO   PUNCT
        IFEQ ']',PLST1
        INCB TUN
        SETB M,K_LST-PG
        DO   WAITP
        SETB OPR,']'
        GO   ELEMS
PLST1   = HERE                  ;   and so is []
        SYM  TV,S_NIL
        GO   PTERM
PARGS   = HERE                  ; f( ...: the arguments become a list first
        MOV  ATOM,TV
        SETB M,K_FN-PG
        DO   WAITP
        SETB OPR,')'
ELEMS   = HERE                  ; LEFT = the list, ATOM = the cell where it goes on, OPR = the bracket that ends it
        NEWVAR
        MOV  LEFT,W
        MOV  ATOM,W
ELEM    = HERE
        SETB M,K_ELEM-PG
PUSH9   = HERE
        DO   WAITP
        SETB MAXP,<999
        SETB MAXP+1,>999
        GO   PARSE
K_ELEM  = HERE
        MOV  W,RES
        MOV  Y,ATOM
        DO   PAIR
        MOV  ATOM,Y
        DO   PUNCT
        IFEQ 44,ELEM            ; (,)
        SUBC OPR
        IFZ  ELEM2
        SETB M,K_TAIL-PG
        GET  PCH
        IFNE '|',ELEME
        GET  OPR
        IFEQ ']',PUSH9
ELEME   = HERE
        SYNTAX 23
ELEM2   = HERE
        SYM  W,S_NIL
        GO   TAIL1
K_TAIL  = HERE
        DO   PUNCT
        IFNE ']',ELEME
        MOV  W,RES
TAIL1   = HERE
        STORE ATOM,W
        MOV  W,LEFT
        DEREF
        MOV  RES,W
RETP    = HERE                  ; the term RES is done: back to what waits for it
        NATIVE WPOP,WPOP
        MOV  LEFT,W
        MOV  MAXP,X
        MOV  ATOM,Y
        GET  N
        PUT  OPR
        GET  M
        NATIVE POLL,JUMP
K_PAR   = HERE
        DO   PUNCT
        IFNE ')',CLOSEE
K_LST   = HERE
        MOV  LEFT,RES
        GO   PLAIN
K_CUR   = HERE
        DO   PUNCT
        IFNE '}',CLOSEE
        SYM  W,F_CURLY
        DO   MK1
        GO   PLAIN
CLOSEE  = HERE
        SYNTAX 23
K_FN    = HERE
        MOV  F,ATOM
        MOV  W,RES
        DO   FROML
        MOV  LEFT,W
        GO   PLAIN
K_PRE   = HERE
        GOFAR KPRE
K_INF   = HERE
        GOFAR KINF
K_END   = HERE
        GOFAR KEND
; ============================================================
;  Page 12: operators
; ============================================================
        AT   CORE+$C00
PG = HERE
; ---- a name: by itself, or before a bracket, or an operator before its term
PATOM   = HERE
        GET  FNCT
        IFZ  PATOM1
        GOFAR PARGS
PATOM1  = HERE
        SETB OPT,FY
        FINDOP
        IFZ  PATOM5
        MOV  ATOM,TV
        DO   OPLINE
        GET  OPT
        PUT  LPR
        DO   TOKEN              ; an operator. But if nothing comes that could be its term, it is only a name here
        SETB TUN,1
        IFEQ T_ATOM,PATOM3
        IFEQ T_TERM,PATOM8
        IFNE T_PUNCT,PATOM7
        GET  TV
        IFEQ '(',PATOM4
        IFEQ '[',PATOM4
        IFEQ '{',PATOM4
PATOM7  = HERE
        MOV  LEFT,ATOM
        GOFAR PLAIN
PATOM5  = HERE
        GOFAR PTERM
PATOM3  = HERE
        GET  FNCT
        IFNZ PATOM4
        SETB OPT,XFX            ; another operator: if it can only stand between two, the first is its first part
        FINDOP
        IFZ  PATOM4
        SETB OPT,FY
        FINDOP
        IFZ  PATOM7
PATOM4  = HERE
        LESSW MAXP,OPP          ; (X = \+ a is taken too, though strictly \+ binds too loosely there)
        IFZ  PATOM9
        MOV  OPP,MAXP
PATOM9  = HERE
        MOV  LEFT,OPP
        SETB M,K_PRE-PGB
        DO   WAITP
        MOV  MAXP,OPP
        GET  LPR
        IFEQ FY,PATOMA          ; fy: the same again may follow
        ADDW MAXP,-1
PATOMA  = HERE
        GOFAR PARSE
PATOM8  = HERE                  ; a - before a number belongs to it
        MOV  W,ATOM
        WSYM S_MINUS,PATOMB
        GO   PATOM4
PATOMB  = HERE
        MOV  W,TV
        RANK
        IFNE 1,PATOM4
        SETB TUN,0
        VALUE
        NEGR
        MKNUM
        MOV  TV,W
        GOFAR PTERM
; ---- after a term: does an operator come that takes it as its first part?
INFIX   = HERE
        DO   TOKEN
        IFEQ T_ATOM,INFIX1
        IFNE T_PUNCT,INFIX9
        SETB OPR,0              ; , and | are operators too: lines 0 and 1 of the table
        GET  TV
        IFEQ 44,INFIX2
        SETB OPR,4
        IFEQ '|',INFIX2
INFIX9  = HERE                  ; no: the term is done
        SETB TUN,1
        MOV  RES,LEFT
        GOFAR RETP
INFIX1  = HERE
        SETB OPT,XFX
        FINDOP
        IFZ  INFIX9
INFIX2  = HERE
        DO   OPLINE
        LESSW MAXP,OPP
        IFNZ INFIX9
        MOV  X,OPP              ; what stands before it may bind as loosely as itself only for yfx
        GET  OPT
        IFEQ YFX,INFIX3
        ADDW X,-1
INFIX3  = HERE
        LESSW X,LPR
        IFNZ INFIX9
        SETB M,K_INF-PGB
        DO   WAITP
        MOV  MAXP,OPP           ;   and what stands after it only for xfy
        GET  OPT
        IFEQ XFY,INFIX4
        ADDW MAXP,-1
INFIX4  = HERE
        GET  TK                 ; =( was read as if it were the start of =(a,b): the bracket has to be read again
        IFNE T_ATOM,PATOMA
        GET  FNCT
        IFZ  PATOMA
        SETB TK,T_PUNCT
        SETB TV,'('
        SETB TUN,1
        GO   PATOMA

P_SEED  = HERE                  ; $seed(N): the number that random goes on from. The wait for each key changes it. If N is known it is set
        ARG1
        IFZ  SEED1
        VALUE
        MOV  RN,R0
        OK
SEED1   = HERE
        MOV  R0,RN
        MOV  R2,ZERO
        MKNUM
        ANS  1
; ============================================================
;  Page 13: more about operators, and terms made of lists
; ============================================================
        AT   CORE+$D00
PG = HERE
KPRE    = HERE                  ; an operator before its term
        MOV  LPR,LEFT
        MOV  F,ATOM
        SETB T,1
        DO   SYMN
        DO   MK1
        GOFAR INFIX
KINF    = HERE                  ; an operator between two terms
        DO   OPATOM
        MOV  F,W
        SETB T,2
        DO   SYMN
        MOV  Y,W
        TOPW
        NEWST
        STORE X,LEFT
        ADDW X,2
        STORE X,RES
        MOV  LEFT,W
        DO   OPLINE
        MOV  LPR,OPP
        GOFAR INFIX
MK1     = HERE                  ; LEFT = a term with the functor W and the one argument RES
        MOV  Y,W
        TOPW
        NEWST
        STORE X,RES
        MOV  LEFT,W
        BACK
OPATOM  = HERE                  ; W = the name of the operator in line OPR
        GET  OPR
        PUT  S
        SETB S+1,>OPS
        FETCH W,S
        BACK
OPLINE  = HERE                  ; OPP and OPT = how loosely it binds, and its type
        DO   OPATOM
        FETCH2 OPP,S
        GET  OPP+1
        ANDT $F0
        PUT  OPT
        GET  OPP+1
        ANDT 7
        PUT  OPP+1
        BACK
; ---- SETOP: the atom TV becomes an operator. R0 and R1 = how loosely it binds, and in the top half of R1 its type
SETOP   = HERE
        GET  R1
        ANDT $F0
        PUT  OPT
        FINDOP
        IFNZ SETOP3
        SETB D,1                ; a new one: into the first line of the table that is free
SETOP1  = HERE
        FROM D,OPS
        IFZ  SETOP2
        GET  D
        ADDT 4
        PUT  D
        IFNE 1,SETOP1
        WRONG 14
SETOP2  = HERE
        GET  D
        ADDT -1
        PUT  OPR
SETOP3  = HERE
        BYTE TV,0               ; bit 0 of a symbol's first byte says that it is an operator
        IFODD SETOP4
        ADDT 1
        SETBYTE TV,0
SETOP4  = HERE
        DO   OPATOM
        GET  R1
        ANDT 7
        ADDC R0                 ; (0 for 0. No other sum of the two is 0: 1200 is $4B0)
        IFZ  SETOP5
        STORE S,TV
        ADDW S,2
        STORE S,R0
        BACK
SETOP5  = HERE                  ; 0: it is none any more, and the line is free
        STORE S,ZERO
        BACK
; ---- FROML: W = the term with the name F and the arguments that are in the list W. (With none it is F itself)
FROML   = HERE
        MOV  GOAL,W
        SETB AR,0
FROML1  = HERE
        RANK
        IFNE 3,FROML2
        YSYM F_DOT,FROML3
FROMLE  = HERE
        WRONG 7
FROML2  = HERE
        WSYM S_NIL,FROML4
        GO   FROMLE
FROML3  = HERE
        INCB AR
        ADDW S,2
        GETS
        GO   FROML1
FROML4  = HERE
        MOV  W,F
        GET  AR
        IFZ  FROML9
        DO   SYMN
        MOV  Y,W
        DO   MKST
        MOV  R0,W
        MOV  W,GOAL
FROML5  = HERE
        RANK
        GETS
        STORE X,W
        ADDW X,2
        GETS
        DECB AR
        IFNZ FROML5
        MOV  W,R0
FROML9  = HERE
        BACK
MKST    = HERE                  ; W = a new term with the functor Y. X = where its first part goes
        TOPW
        YSYM F_DOT,MKST1
        NEWST
        BACK
MKST1   = HERE
        MOV  X,H                ; a pair has only its parts
        BUMP2
        BUMP2
        BACK
; ============================================================
;  Page 14: predicates about terms
; ============================================================
        AT   CORE+$E00
PG = HERE
; ---- functor(T,Name,N)
P_FUNCTOR = HERE
        ARG1
        RANK
        IFZ  FUNCTR2
        SETB D,0
        IFNE 3,FUNCTR1          ; a constant is its own name
        MOV  F,Y
        ARITY
        PUT  D
        DO   SYM0
FUNCTR1 = HERE
        IS   2
        GET  D
        NUMT
        ANS  3
FUNCTR2 = HERE                  ; a new one, with nothing in it yet
        NATIVE DEREF,ARG3
        INT8
        PUT  D
        IFZ  FUNCTR4
        ARG2
        ISATOM
        MOV  F,W
        GET  D
        DO   SYMN
        MOV  Y,W
        DO   MKST
FUNCTR3 = HERE
        STORE X,ZERO
        ADDW X,2
        DECB D
        IFNZ FUNCTR3
        ANS  1
FUNCTR4 = HERE
        ARG2
        ANS  1
; ---- $arg(N,T,A)
P_ARG   = HERE
        ARG2
        RANK
        IFNE 3,ARGE
        MOV  F,Y
        ARG1
        INT8
        IFZ  ARG9
        ADDT -1
        IFNEG ARG9              ; (nothing has more than 119)
        PUT  D
        ARITY
        PUT  N
        GET  D
        SUBC N
        IFPOS ARG9
        GET  D
        ADDC D
        ADDWT S
        GETS
        ANS  3
ARG9    = HERE
        FAILS
ARGE    = HERE
        WRONG 6
; ---- $univ(T,[F|Args]): T = the term
P_UNIV  = HERE
        ARG2
        RANK
        IFEQ 3,UNIV0
        IFNZ UNIV2
        WRONG 1
UNIV2   = HERE
        WRONG 7
UNIV0   = HERE
        GETS
        MOV  L0,W
        GETS
        WSYM S_NIL,UNIV1        ; (with no arguments the first may be a number)
        MOV  GOAL,W
        MOV  W,L0
        ISATOM
        MOV  F,W                ; (not before it is known to be an atom: a message about what is wrong needs the old F)
        MOV  W,GOAL
        DO   FROML
        ANS  1
UNIV1   = HERE
        MOV  W,L0
        ANS  1
; ---- the six that compare terms: D has a bit for each answer that is right. And compare(O,A,B)
K_ORDS  = HERE
        ARG1
        ARGX 2
        DO   ORDER
        ANDC D
        IFZ  ARG9
        OK
P_COMPARE = HERE
        ARG2
        ARGX 3
        DO   ORDER
        SYM  W,S_LT
        IFEQ 1,COMP1
        SYM  W,S_EQ
        IFEQ 2,COMP1
        SYM  W,S_GT
COMP1   = HERE
        ANS  1
; ---- $opis(Name,K,P,T): Name is an operator of the kind K: before, between, or after. P = how loosely it binds, and T = its type
P_OPIS  = HERE
        ARG1
        MOV  TV,W
        ARG2
        GET  W
        PUT  OPT
        FINDOP
        IFZ  ARG9
        DO   OPLINE
        MOV  W,OPP
        GET  W+1
        ADDT $40
        PUT  W+1
        IS   3
        GET  OPT
        NUMT
        ANS  4
P_GETC  = HERE                  ; $getc(C): the next character, as a number. -1 is the end
        SETB PROMPT,1
        GETCH
        IFZ  GETC1
        IFNE 13,GETC2
        SETB T,10
GETC2   = HERE
        NUMT
        ANS  1
GETC1   = HERE
        SETB W,$FF
        SETB W+1,$7F
        ANS  1
; ============================================================
;  Page 15: text
; ============================================================
        AT   CORE+$F00
PG = HERE
; ---- TEXTOF: the letters of W: an atom, a number, or a variable, which is _ and a number. They are in TBUF from byte 1 on, and CNT = TBUF's byte 0 = how many
TEXTOF  = HERE
        RANK
        IFZ  TEXTV
        IFEQ 1,TEXTN
        IFEQ 3,TEXTE
        FETCH2 S,W
        BYTE S,0
        PUT  CNT
        ADDT 1
        PUT  N
        SETB Y,0
        SETB Y+1,>TBUF
        COPYB
        BACK
TEXTE   = HERE
        WRONG 5
TEXTV   = HERE
        MOV  X,W
        NUMX
        VALUE
        SETB SGN,'_'
        GO   TEXTN1
TEXTN   = HERE
        SETB SGN,0
        VALUE
        GET  R3
        IFPOS TEXTN1
        NEGR
        SETB SGN,'-'
TEXTN1  = HERE                  ; its digits come from the last one on
        MOV  L0,R0
        MOV  L2,R2
        SETB D,12
TEXTN2  = HERE
        SETB R0,10
        SETB R1,0
        MOV  R2,ZERO
        NATIVE DIVIDE,DIVIDE
        DECB D
        GET  Q0
        ADDT '0'
        TO   D,TBUF
        SAME L0,ZERO
        IFNZ TEXTN2
        SAME L2,ZERO
        IFNZ TEXTN2
        GET  SGN
        IFZ  TEXTN3
        DECB D
        GET  SGN
        TO   D,TBUF
TEXTN3  = HERE
        SETB T,12
        SUBC D
        PUT  CNT
        PUT  N
        GET  D
        PUT  S
        SETB S+1,>TBUF
        SETB Y,1
        SETB Y+1,>TBUF
        COPYB
        GET  CNT                ; (N is 0 now)
        TO   N,TBUF
        BACK
; ---- $codes(X,L): L = the characters of an atom or a number, as numbers. $atom(L,A), $num(L,N): the other way
P_CODES = HERE
        ARG1
        IFZ  TEXTE
        DO   TEXTOF
        SETB D,1
        NEWVAR
        MOV  GOAL,W             ; GOAL = the list, and Y = the cell where it goes on
        MOV  Y,W
CODES1  = HERE
        GET  CNT
        IFZ  CODES2
        DECB CNT
        FROM D,TBUF
        NUMT
        INCB D
        DO   PAIR
        GO   CODES1
CODES2  = HERE
        SYM  W,S_NIL
        STORE Y,W
        MOV  W,GOAL
        ANS  2
P_TONUM = HERE                  ; (it is read as if it came from a file)
        DO   LISTTB
        GET  ZERO
        TO   D,TBUF
        MOV  HOLE,SRC
        GET  SMODE
        PUT  D
        SETB SRC,1
        SETB SRC+1,>TBUF
        SETB SMODE,3
        SETB AR,0
TONUM1  = HERE
        GETCH
        IFZ  TONUM8
        IFLT 33,TONUM1          ; (spaces before it)
        IFNE '-',TONUM2
        INCB AR
        GETCH
TONUM2  = HERE
        KIND
        IFNE CK_DIGIT,TONUM8
        DO   NUMBER
        GET  UNG
        IFNZ TONUM8
        MOV  SRC,HOLE
        GET  D
        PUT  SMODE
        GET  AR
        IFZ  TONUM3
        NEGR
TONUM3  = HERE
        MKNUM
        ANS  2
TONUM8  = HERE                  ; it is no number
        SETB UNG,0
        MOV  SRC,HOLE
        GET  D
        PUT  SMODE
        FAILS

; ============================================================
;  Page 16: more text, and what is left
; ============================================================
        AT   CORE+$1000
PG = HERE
LISTTB  = HERE                  ; the list of characters ARG1 goes into TBUF, from byte 1. They may be numbers, or atoms of one letter. D = where it ends
        ARG1
        SETB D,1
LISTT1  = HERE
        RANK
        IFNE 3,LISTT3
        YSYM F_DOT,LISTT2
LISTTE  = HERE
        WRONG 7
LISTT2  = HERE
        GETS
        DO   CHARW
        TO   D,TBUF
        INCB D
        IFZ  LISTTE
        GETS
        GO   LISTT1
LISTT3  = HERE
        WSYM S_NIL,LISTT4
        GO   LISTTE
LISTT4  = HERE
        BACK
CHARW   = HERE                  ; T = the character W: a number, or an atom of one letter
        GET  W+1
        IFEQ $40,CHARW1
        ISATOM
        FETCH2 Y,W
        BYTE Y,1
        BACK
CHARW1  = HERE
        GET  W
        BACK
P_PUT   = HERE                  ; put_char(C)
        ARG1
        DO   CHARW
        PUTC
SOLO    = HERE
        SETB LASTC,CK_SOLO
        OK
P_LP    = HERE                  ; $lp: a (. Right after an operator that stands before its term a space comes first: without one it would be read as -(a,b)
        GET  PRE
        IFZ  LP1
        SAY  32
LP1     = HERE
        SAY  '('
        GO   SOLO
; ---- $out(X,Q): an atom, a number or a variable is written. With Q = 1 an atom is in quotes if it could not be read back without. If its first character
;      would run together with the last one that was written, a space comes first
P_OUT   = HERE
        ARG2
        GET  W
        PUT  QUOTE
        ARG1
        RANK
        IFEQ 2,OUT1
        SETB QUOTE,0            ; (only an atom may need them)
OUT1    = HERE
        DO   TEXTOF
        GET  CNT
        IFZ  OUT5
        SETB N,1
        FROM N,TBUF
        KIND
        PUT  M
        GET  QUOTE
        IFZ  OUT6
        GET  M
        IFEQ CK_LOW,OUT2        ; letters and digits,
        IFEQ CK_SYM,OUT2        ;   or only signs,
        WSYM S_NIL,OUT6         ;   or one of these
        WSYM S_CURLY,OUT6
        WSYM S_CUT,OUT6
        WSYM S_SEMI,OUT6
        GO   OUTQ
OUT2    = HERE
        SETB D,1
        FROM D,TBUF             ; (a . alone needs them too: it would end the term)
        IFNE '.',OUT21
        GET  CNT
        IFEQ 1,OUTQ
OUT21   = HERE
OUT3    = HERE
        FROM D,TBUF
        KIND
        SUBC M
        IFZ  OUT4
        GET  M                  ; not the same kind: it is all right only for small letters, capitals and digits
        IFNE CK_LOW,OUTQ
        GET  N
        IFZ  OUTQ
        IFLT CK_SYM,OUT4
        GO   OUTQ
OUT4    = HERE
        GET  D
        SUBC CNT
        IFZ  OUT6
        INCB D
        GO   OUT3
OUT5    = HERE                  ; no letters at all
        GET  QUOTE
        IFNZ OUTQ
        OK
OUT6    = HERE
        DO   SPACED
        SETB D,1
OUT7    = HERE
        GET  CNT
        IFZ  OUT9
        DECB CNT
        FROM D,TBUF
        PUTC
        INCB D
        GO   OUT7
OUT9    = HERE                  ; (a number may begin with a sign, and it ends with a digit: that is what counts for what comes next)
        DECB D
        FROM D,TBUF
        KIND
        PUT  M
        DO   SPACED0
        OK
OUTQ    = HERE
        GOFAR OUTQ0

PUNCT   = HERE                  ; T = PCH = the bracket or comma that comes next, or 0 if something else does
        DO   TOKEN
        SETB PCH,0
        IFNE T_PUNCT,PUNCT1
        GET  TV
        PUT  PCH
PUNCT1  = HERE
        GET  PCH
        BACK
WAITP   = HERE
        MOV  W,LEFT
        MOV  X,MAXP
        MOV  Y,ATOM
        GET  OPR
        PUT  N
        NATIVE WPUSH,WPUSH
        BACK
P_CP    = HERE                  ; $cp(N): which choice point is the newest, as a number
        MOV  X,B
        NUMX
        ANS  1
; ============================================================
;  Page 17: the rest
; ============================================================
        AT   CORE+$1100
PG = HERE
; ---- ORDER: T = 1: W comes before X, 2: they are the same, 4: after. Variables, numbers, atoms, and what has parts: first by how many it has, then by its name, and
;      then part by part
ORDER   = HERE
        NATIVE WPINIT,WPINIT
ORDER1  = HERE
        MOV  R0,X
        RANK
        PUT  M
        MOV  L0,W
        MOV  L2,S
        MOV  Q2,Y
        MOV  W,R0
        RANK
        SUBC M
        IFNZ ORDER7
        GET  M
        IFEQ 1,ORDERN
        IFEQ 3,ORDERP
        SAME L0,W
        IFZ  ORDER2
        GET  M
        IFNZ ORDERA
        LESSW L0,W              ; two variables: the older one is first
        GO   ORDER8
ORDERP  = HERE
        SAME Q2,Y
        IFNZ ORDER4
        BYTE Y,3                ; the same functor: how many arguments, and W and X = where they are
        PUT  N
        MOV  W,L2
        MOV  X,S
ORDER3  = HERE
        DECB N
        IFZ  ORDER1
        NATIVE WPUSH,WPUSH                   ; not the last: the others wait
        GO   ORDER1
ORDER2  = HERE                  ; these two are the same. On with those that wait
        NATIVE WPOP,WPOP
        IFZ  ORDER9
        ADDW W,2
        ADDW X,2
        GO   ORDER3
ORDER9  = HERE
        SETB T,2
        BACK
ORDERN  = HERE                  ; two numbers
        VALUE
        MOV  Q0,R0
        MOV  Q2,R2
        MOV  W,L0
        VALUE
        MOV  L0,R0
        MOV  L2,R2
        MOV  R0,Q0
        MOV  R2,Q2
        NATIVE CMP32,CMP32
        IFEQ 2,ORDER2
        BACK
ORDER4  = HERE                  ; two functors
        BYTE Q2,3
        PUT  M
        BYTE Y,3
        SUBC M
        IFNZ ORDER7
        MOV  L0,Q2
        ADDW L0,-1
        MOV  W,Y
        ADDW W,-1
ORDERA  = HERE                  ; two names, letter by letter
        FETCH2 L0,L0
        FETCH2 W,W
        BYTE L0,0
        PUT  L2                 ; how long they are
        BYTE W,0
        PUT  L3
ORDERA1 = HERE
        GET  L2
        IFZ  ORDERA2
        GET  L3
        IFZ  ORDERA3
        ADDW L0,1
        ADDW W,1
        DECB L2
        DECB L3
        BYTE L0,0
        PUT  R0
        BYTE W,0
        SUBC R0
        IFZ  ORDERA1
        GO   ORDER7
ORDERA2 = HERE                  ; the first is at its end: it is before the other one, or they are the same (foo/1 and foo/1 cannot be)
        GET  L3
        IFZ  ORDER2
ORDER7  = HERE                  ; T = the second less the first: is it more?
        IFNEG ORDERA3
        SETB T,1
        BACK
ORDER8  = HERE                  ; T = 1: less, 0: more
        IFNZ ORDERB
ORDERA3 = HERE
        SETB T,4
ORDERB  = HERE
        BACK
PAIR    = HERE                  ; the cell at Y becomes a pair of W and a new cell: that one is Y afterwards
        MOV  X,W
        TOPW
        STORE Y,W
        STORE H,X
        BUMP2
        MOV  Y,H
        NEWVAR
        BACK
; ---- $read(P,T,Vs): P = which prompt
P_READ  = HERE
        ARG1
        GET  W
        PUT  PROMPT
        DO   READ
        IS   2
        MOV  W,VARL
        ANS  3
; ============================================================
;  Page 18: clause/2, and what is wrong with a text
; ============================================================
        AT   CORE+$1200
PG = HERE
; ---- while $cl builds a clause's body as a term, the instructions for a body come here from I_NECK, I_CALL, I_EXEC, I_CUT and I_PROCEED. BODY is
;      what the body is to be made equal to. The goals become (A,(B,C)): HOLE is the cell where the next one goes
K_DNECK = HERE
        ADDW ROWP,1
        NEWVAR
        MOV  HOLE,W
        MOV  GOAL,W
        ROWON
K_DGOAL = HERE                  ; a goal: its arguments are in ARGS
        DO   CALLTM
DGOAL2  = HERE                  ; W is the goal
        GET  NLIVE
        IFNEG DGOAL3
        MOV  R0,W               ; not the last: (W, ...)
        TOPW
        STORE HOLE,W
        SYM  Y,F_AND
        NEWST
        STORE X,R0
        ADDW X,2
        STORE X,ZERO
        MOV  HOLE,X
        ROWON
DGOAL3  = HERE
        STORE HOLE,W
        MOV  W,GOAL
        GO   DEND1
K_DCUT  = HERE
        SYM  W,S_CUT
        ADDW ROWP,1
        SETB NLIVE,0
        BYTE ROWP,0
        IFNE @I_PROCEED,DGOAL2
        DECB NLIVE              ; (the last goal, if PROCEED comes next)
        GO   DGOAL2
K_DEND  = HERE                  ; a fact
        SYM  W,S_TRUE
DEND1   = HERE
        SETB DECO,0
        MOV  X,BODY
        NATIVE POLL,MATCH1
; ---- What is wrong with the text: T. EMSG keeps it. In a file the rest of the clause is passed over, and at the keyboard the rest of the line
SYNERR  = HERE
        PUT  D
        SETB RSP,LINKS          ; (nobody goes back from here)
        GET  EMSG
        IFNZ SYNER1             ; (it went wrong again while passing over the rest)
        GET  D
        PUT  EMSG
        MOV  ELINE,LINE
        GET  SMODE
        IFNZ SYNER2
        DO   NOLINE
        GO   SYNER3
SYNER2  = HERE
        GET  TUN
        IFNZ SYNER1
        GET  TK
        IFZ  SYNER3
SYNER1  = HERE
        DO   TOKEN
        IFZ  SYNER3
        IFNE T_EOF,SYNER1
SYNER3  = HERE
        GET  EMSG
        GOFAR K_ERR

; ---- CARDN: the file that ARG1 names is looked for on the card. Its letters become capitals, and if there is no dot in it, .PL comes after it.
;      T = 0: SLOT, DSEC and DOFF say where its entry is
CARDN   = HERE
        ARG1
        DO   TEXTOF
        SETB D,0
        SETB M,0
CARDN1  = HERE
        INCB D
        FROM D,TBUF
        IFNE '.',CARDN2
        PUT  M
CARDN2  = HERE
        IFLT 'a',CARDN3
        ADDT -32
        TO   D,TBUF
CARDN3  = HERE
        GET  CNT
        SUBC D
        IFNZ CARDN1
        INCB D
        GET  M
        IFNZ CARDN4
        GET  D
        PUT  Y
        SETB Y+1,>TBUF
        SETB S,<M_PL
        SETB S+1,>M_PL
        SETB N,3
        COPYB
        GET  Y
        PUT  D
CARDN4  = HERE
        GET  ZERO               ; a 0 after the name, and at byte 13: SDFND wants both
        TO   D,TBUF
        SETB D,13
        TO   D,TBUF
        DO   CARDM
FINDF   = HERE
        SETB SDNB,1
        NATIVE SDFND,SDFND
        BACK
; ============================================================
;  Page 19: more writing
; ============================================================
        AT   CORE+$1300
PG = HERE
OUTQ0   = HERE                  ; in quotes
        SETB M,CK_LOW
        DO   SPACED
        SAY  QUOTE_
        SETB D,0
OUTQ1   = HERE
        GET  CNT
        IFZ  OUTQ9
        DECB CNT
        INCB D                  ; (byte 0 has their number)
        FROM D,TBUF
        IFEQ QUOTE_,OUTQ2
        IFEQ 92,OUTQ2
        IFEQ 10,OUTQ3
        PUTC
        GO   OUTQ1
OUTQ2   = HERE                  ; (two of them are one)
        PUT  M
        PUTC
        GET  M
        PUTC
        GO   OUTQ1
OUTQ3   = HERE
        SAY  92
        SAY  'n'
        GO   OUTQ1
OUTQ9   = HERE
        SAY  QUOTE_
        OK
SPACED  = HERE                  ; what starts now is of the kind M: is a space needed?
        DO   SPACED0
        IFEQ CK_SOLO,SPACED9
        SUBC Q0
        IFNZ SPACED9
        SAY  32
SPACED9 = HERE
        BACK
SPACED0 = HERE                  ; LASTC = T = the kind M, and Q0 = what it was. Letters and digits are one kind here
        MOV  Q0,LASTC
        GET  M
        IFEQ CK_SOLO,SPACED1
        IFEQ CK_SYM,SPACED1
        SETB T,CK_LOW
SPACED1 = HERE
        PUT  LASTC
        BACK
K_SUMS  = HERE                  ; a call has a sum in it that the machine code does not know: $sum(that call)
        GET  F                  ; ($is is what those rules call: it is not to come here again)
        IFEQ <F_ISS,SUMS1
        DO   CALLTM
        SYM  F,F_SUM
SUMS3   = HERE
        PUTARG 1
        NATIVE POLL,CALLF1
K_TRACE = HERE                  ; a call that the person wants to see: $trace(that call)
        DO   CALLTM
        SYM  F,F_TRACE
        GO   SUMS3
SUMS1   = HERE
        SYM  F,F_IS
        WRONG 3
CALLTM  = HERE                  ; W = the call F as a term. Its arguments are in ARGS
        MOV  W,F
        GET  F
        IFODD CALLT1
        BACK
CALLT1  = HERE
        TOPW
        MOV  Y,F
        NEWST
        MOV  Y,X
        ARITY
        PUT  N
        ADDC N
        PUT  N
        SETB S,0
        SETB S+1,>ARGS
        COPYB
        BACK
VISIT   = HERE                  ; the T words from Y on. PASS = 1: they are made new
        PUT  N
        GET  PASS
        IFNZ VISIT1
        GOFAR MARK
VISIT1  = HERE
        GET  N
        IFZ  SPACED9
        FETCH W,Y
        NATIVE NEWADR,NEWADR
        STORE Y,W
        ADDW Y,2
        DECB N
        GO   VISIT1
; ---- a variable. The list VARL has a pair Name = Var for each that there is already
TOKVAR  = HERE
        GET  D
        IFNE 2,TOKVA1
        SETB N,1
        FROM N,TBUF
        IFNE '_',TOKVA1
        NEWVAR                  ; _ is a new one every time
        GO   TOKVA6
TOKVA1  = HERE
        DO   NAMED
        MOV  Q0,W
        MOV  W,VARL
TOKVA2  = HERE
        RANK
        IFZ  TOKVA4
        GETS                    ; the first one of the list: Name = Var
        MOV  R0,S
        RANK
        GETS
        SAME W,Q0
        IFZ  TOKVA3
        MOV  S,R0
        GETS
        GO   TOKVA2
TOKVA3  = HERE                  ; this is it. Its second part is the variable
        GETS
        GO   TOKVA6
TOKVA4  = HERE                  ; a new one
        TOPW
        SYM  Y,F_EQ
        NEWST
        STORE X,Q0
        ADDW X,2
        STORE X,ZERO
        MOV  Q0,X
        MOV  Y,VHOLE
        DO   PAIR
        MOV  VHOLE,Y
        MOV  W,Q0
TOKVA6  = HERE
        GOFAR TOKTRM

; ============================================================
;  Page 20: files on the card. docs/sd-card.md has the layout of a card
; ============================================================
        AT   CORE+$1400
PG = HERE
CARDM   = HERE                  ; the card is started. One sector's buffer is all there is: so not while a file is open
        GET  SMODE
        ADDC OUTM
        IFZ  CARDM1
        WRONG 20
CARDM1  = HERE
        NATIVE SDMNT,SDMNT
        BACK
P_SEE   = HERE                  ; $see(Name): what is read comes from that file from now on
        DO   CARDN
        IFNZ CARDF
        DO   OPENF
        MOV  LINE,ZERO
        INCB LINE
        INCB SMODE
        OK
CARDF   = HERE
        FAILS
K_ERR   = HERE                  ; an error: see ERR0
        PUT  D
        GET  SYSF               ; still at power-on? Then only K_HELP was at the card. Nobody has asked for it, so nothing is wrong
        IFNZ HELP9A
        GOFAR ERR0
HELP9A  = HERE
        GOFAR HELP9
OPENF   = HERE                  ; GETCH gives the characters of the file that was found, from now on
        MOV  C3,SLOT            ; a file's sector: the entry's number, and then which of its own
        SETB C4,$FF             ; (the one after this is the first)
        SETB SRC,<SDEND         ; (nothing of a sector is left to take)
        SETB SRC+1,>SDEND
        MOV  UNG,ZERO           ; (what was given back was from the line with the question)
        BACK
P_TELL  = HERE                  ; $tell(Name): what is written goes to that file
        DO   CARDN
        IFZ  TELL1
        NATIVE SDMNT,SDDIR                 ; there is none of that name: the first entry that is free. (The name that is no name: see sd.asm)
        SETB SDNB,13
        NATIVE SDFND,SDFND
        IFZ  TELL1
        WRONG 18
TELL1   = HERE
        SETB CNT,1              ; the name goes into the entry
        MOV  D,DOFF
TELL2   = HERE
        FROM CNT,TBUF
        TO   D,SDBUF
        INCB CNT
        INCB D
        FROM CNT,TBUF
        IFNZ TELL2
        TO   D,SDBUF
        SETB T,7
        NATIVE SDDIO,SDDIO
        MOV  C3,SLOT
        SETB C4,0
        SETB OUTP,<SDBUF
        SETB OUTP+1,>SDBUF
        INCB OUTM
        OK
P_TOLD  = HERE                  ; told: the file is done
        GET  OUTM
        IFZ  TOLD1
        GET  C4                 ; how long it is: 512 for each sector that is full, and how far OUTP is into this one
        ADDC C4
        ADDC OUTP+1
        ADDT 7                  ; (less $F9, the page of SDBUF)
        PUT  OUTP+1
        MOV  R0,OUTP
        GET  ZERO                ; a 0 after the text, which is not counted
        PUTC
        SETB T,7
        NATIVE SDIO,SDIO
        SETB OUTM,0
        SETB COL,0
        GET  ZERO
        NATIVE SDDIO,SDDIO                 ; (its entry is read)
        GET  DOFF
        ADDT 13
        PUT  D
        GET  R0
        TO   D,SDBUF
        INCB D
        GET  R1
        TO   D,SDBUF
        INCB D
        GET  ZERO
        TO   D,SDBUF
        SETB T,7
        NATIVE SDDIO,SDDIO
TOLD1   = HERE
        OK

P_FILES = HERE                  ; files: the names of the files in Prolog's folder, four on a line
        DO   CARDM
FILES1  = HERE
        FROM DOFF,SDBUF         ; (an entry that starts with a 0 is free)
        IFZ  FILES4
        MOV  D,DOFF
FILES2  = HERE
        FROM D,SDBUF
        IFZ  FILES3
        PUTC
        INCB D
        GO   FILES2
FILES3  = HERE                  ; spaces, until the column is a multiple of 16. At 64 a new line
        SETB T,32
        PUTC
        GET  COL
        ANDT 15
        IFNZ FILES3
        GET  COL
        IFLT 64,FILES4
        SETB T,10
        PUTC
FILES4  = HERE
        NATIVE SDNXT,SDNXT
        IFNZ FILES1
        OK
; ============================================================
;  Page 21: more about files, and predicates that are there
; ============================================================
        AT   CORE+$1500
PG = HERE
P_SEEN  = HERE                  ; seen: back to the keyboard
        DO   NOLINE
        SETB SMODE,0
        SETB STAMP,0
        OK
P_STAMP = HERE                  ; $stamp: each time that something is read in has a number of its own: see ADDCL
        INCB FILENO
        IFNZ STAMP1
        INCB FILENO
STAMP1  = HERE
        PUT  STAMP
        OK
P_GET   = HERE                  ; $get(C,N): N = the cell C
        ARG1
        GET  W
        PUT  D
        FROM D,$FE00
        NUMT
        ANS  2
P_LN    = HERE                  ; $ln(N): in which line of the file we are. It fails if there is no file
        GET  SMODE
        IFZ  NEXTF
        MOV  R0,ELINE
        MOV  R2,ZERO
        MKNUM
        ANS  1
P_ISOP  = HERE                  ; $isop(A): the atom A is an operator
        ARG1
        BYTE W,0
        IFODD ISOP1
        FAILS
ISOP1   = HERE
        OK
P_BACK  = HERE                  ; $back: the last key is given back
        DECB KHEAD
        OK
NEXTF   = HERE
        FAILS
P_SET   = HERE                  ; $set(A,V): the cell A of page $FE = V
        ARG1
        GET  W
        PUT  D
        ARG2
        GET  W
        TO   D,$FE00
        OK

P_KEY   = HERE                  ; $key(N): waits for one key, without Enter
        NATIVE GETKEY,GETKEY
        GOFAR GETC2
; ---- the collector itself. prolog-gc.asm says how it works
K_GC    = HERE
        MOV  HSAVE,H
        SETB PASS,0
        INCB H+1                ; the map: 8 pages. All of it is 0 at first
        PUT  MAPPG
        ADDT 7
        PUT  H+1                ; (so the work stack ends before the map)
        SUBC SP+1
        IFPOS GCFULL
        SETB Y,0
        GET  MAPPG
        PUT  Y+1
GC1     = HERE
        STORE Y,ZERO
        ADDW Y,2
        GET  H+1
        SUBC Y+1
        IFPOS GC1
        DO   GCROOT             ; every word that can be reached gets its mark
        MOV  H,HSAVE
        INCB PASS
        SETB CNT,0
        SETB S,0                ; the tables: how far the marks before each half page reach
        SETB S+1,>HEAP
        MOV  Y,S
        ADDW Y,-2
        MOV  X,Y                ; (kept for the walk over the heap)
GC2     = HERE
        MOV  W,Y
        NATIVE NEWADR,NEWADR
        GET  W
        TO   CNT,UPLO
        GET  W+1
        TO   CNT,UPHI
        SETB T,$80
        ADDWT Y
        INCB CNT
        IFNZ GC2
        DO   GCROOT             ; every word outside the heap is made new,
        MOV  W,X                ;   and then those of the heap, from the lowest up. S = where the next one goes
GC3     = HERE
        NATIVE NXT,NXT
        IFZ  GC7
        MOV  Y,W
        FETCH W,Y
        GET  CNT
        IFNZ GC5
        WSYM BIG,GC4
        NATIVE NEWADR,NEWADR
        GO   GC6
GC4     = HERE                  ; the two words after BIG are no terms
        SETB CNT,3
GC5     = HERE
        DECB CNT
GC6     = HERE
        STORE S,W
        ADDW S,2
        MOV  W,Y
        GO   GC3
GC7     = HERE
        MOV  H,S
        NATIVE SETHB,SETHB
        GET  SP+1
        SUBC H+1
        IFLT MINFREE+3,GCFULL   ; (a few hundred bytes have to be won, or it would collect for a minute and more before it says that memory is full)
        NATIVE POLL,USER3
GCFULL  = HERE
        MOV  H,HSAVE
        NATIVE POLL,E_ROOM
; ============================================================
;  Page 22: what the collector goes through
; ============================================================
        AT   CORE+$1600
PG = HERE
; ---- everything that a word of the heap can be reached from
GCROOT  = HERE
        SETB Y,0
        SETB Y+1,>ARGS
        ARITY
        DO   VISIT
        SETB Y,TR
        SETB Y+1,$FE
        SETB T,1
        DO   VISIT
ROOTS   = HERE                  ; every frame and every choice point. PASS = 2: SWEEP wants to know which clauses they point at
        MOV  Q0,CONT
        MOV  Q2,B
ROOTS1  = HERE                  ; the frames, from Q0 up to the choice point at Q2
        LESSW Q0,Q2
        IFZ  ROOTS3
        MOV  Y,Q0
        GET  PASS
        IFNE 2,ROOTS2
        FETCH X,Q0
        DO   PIN
        GO   ROOTS22
ROOTS2  = HERE
        ADDW Y,7
        BYTE Q0,6
        DO   VISIT
ROOTS22 = HERE
        FETCH2 Q0,Q0
        GO   ROOTS1
ROOTS3  = HERE
        GET  Q2+1
        IFZ  ROOTS9             ; (the oldest choice point has none before it)
        GET  PASS
        IFNE 2,ROOTS4
        BYTE Q2,ALT+1-NARGS
        DO   PIN
        BYTE Q2,LAST+1-NARGS
        DO   PIN
        GO   ROOTS5
ROOTS4  = HERE
        MOV  Y,Q2
        ADDW Y,CPEND-NARGS
        BYTE Q2,0
        DO   VISIT
        MOV  Y,Q2
        ADDW Y,OLDTR-NARGS
        SETB T,1
        DO   VISIT
        GET  PASS
        IFZ  ROOTS5
        ADDW Y,-4               ; HB is the address after a word, which may have no mark: so the word before it counts
        FETCH W,Y
        ADDW W,-2
        NATIVE NEWADR,NEWADR
        ADDW W,2
        STORE Y,W
ROOTS5  = HERE
        ADDW Q2,PREVB-NARGS
        MOV  Q0,Q2
        ADDW Q0,CONT-PREVB
        FETCH Q0,Q0
        FETCH Q2,Q2
        GO   ROOTS1
ROOTS9  = HERE
        BACK
; ---- MARK: the N words from Y on get a mark, and so does everything that they lead to. (Those that do not lie on the heap get one too, and nobody minds.)
MARK    = HERE
        NATIVE WPINIT,WPINIT
MARK1   = HERE
        GET  N
        IFZ  MARK9
        DECB N
        MOV  W,Y
        ADDW Y,2
MARK2   = HERE                  ; the word at W
        NATIVE MARKX,MARKX
        IFNZ MARK1              ; it had one already, and so has what it leads to
        FETCH W,W
        IFPOS MARK1
        GET  W
        IFODD MARK3
        GO   MARK2
MARK3   = HERE                  ; something with parts: these are next, and what is left of N waits
        GET  N
        IFZ  MARK4
        NATIVE WPUSH,WPUSH
MARK4   = HERE
        NATIVE FIRSTW_,FIRSTW_
        MOV  X,Y
        MOV  Y,W
        ADDW Y,-1
        SETB N,2
        IFZ  MARK1
        MOV  W,Y                ; its functor
        ADDW Y,2
        NATIVE MARKX,MARKX
        IFNZ MARK9
        BYTE X,3
        PUT  N
        MOV  W,X
        WSYM BIG,MARK5
        GO   MARK1
MARK5   = HERE                  ; a number of 32 bits: two words that lead nowhere
        MOV  W,Y
        NATIVE MARKX,MARKX
        ADDW Y,2
        DECB N
        IFNZ MARK5
MARK9   = HERE
        NATIVE WPOP,WPOP
        IFNZ MARK1
        BACK
; ============================================================
;  Page 23: room in the lower half of memory
;
;  Rows, names and the records of predicates are blocks, from the core down. A block lies inside one page. It starts with its length (0 is 256: a
;  whole page), and what it is: FREE_, NAME_, PRED_, CLAUSE_ ... So a page can be walked from its first byte to its end, and no list of the free ones is
;  kept: two that lie side by side become one when somebody walks past.
; ============================================================
        AT   CORE+$1700
PG = HERE
; ---- ALLOC: X = a new block of NEED bytes, of the kind M. NEED is made even, and so are all addresses of blocks
ALLOC   = HERE
        GET  NEED
        ADDT 1
        ANDT $FE
        PUT  NEED
        SETB NEED+1,0
        SETB R1,0
        MOV  X,DBAT             ; the search starts where the last room was found
        GO   ALLOC2
ALLOC1  = HERE
        PUT  X+1
        SETB X,0
ALLOC2  = HERE
        BYTE X,0
        PUT  R0                 ; its length
        BYTE X,1
        IFNZ ALLOC5
ALLOC3  = HERE                  ; a free one. Is what comes after it free too?
        GET  R0
        IFZ  ALLOC7             ; (a whole page)
        ADDC X
        IFZ  ALLOC4             ; (the page ends here)
        PUT  Y
        GET  X+1
        PUT  Y+1
        BYTE Y,1
        IFNZ ALLOC4
        BYTE Y,0
        ADDC R0                 ; then they are one
        PUT  R0
        GO   ALLOC3
ALLOC4  = HERE
        LESSW R0,NEED
        IFZ  ALLOC7
ALLOC5  = HERE                  ; on to the next block,
        GET  R0
        ADDC X
        PUT  X
        GET  R0
        IFZ  ALLOC6
        GET  X
        IFNZ ALLOC2
ALLOC6  = HERE                  ; nothing in this page. If it is the first one that was looked at, a new page comes next,
        GET  X+1
        SUBC DBPAGE
        IFNZ ALLOC62
        PUT  DBPAGE             ;   (0: from now on none is the first)
        DECB DBLOW
        SUBC SYMEND+1           ;   unless the symbols have come so far. (They may have filled the page before it to its end: then it is one less than theirs)
        IFZ  ALLOC61
        IFNEG ALLOC61
        SETB X,0
        GET  DBLOW
        PUT  X+1
        STORE X,ZERO            ; (FREE_ is 0, and so is the length of a whole page)
        GO   ALLOC2
ALLOC61 = HERE                  ; then all the old ones are looked through, from the lowest
        INCB DBLOW
        GO   ALLOC1
ALLOC62 = HERE
        INCB X+1
        IFNE DBTOP,ALLOC1
        NATIVE POLL,E_ROOM
ALLOC7  = HERE                  ; it is big enough. What is left over is a block of its own
        MOV  Y,X
        GET  NEED
        SETBYTE X,0
        ADDWT Y
        GET  R0
        SUBC NEED
        IFZ  ALLOC8
        SETBYTE Y,0
        GET  ZERO
        SETBYTE Y,1
ALLOC8  = HERE
        MOV  DBAT,X
        GET  M
        SETBYTE X,1
        BACK
; ---- FREE: every block whose kind has one of the bits D is free, but if it has PIN_ it only loses that
FREE    = HERE
        SETB X,0
        SETB R0,0               ; (is anything in this page in use?)
        GET  DBLOW
        PUT  X+1
        MOV  DBAT,X
FREE1   = HERE
        BYTE X,1
        PUT  M
        ANDC D
        IFZ  FREE3
        GET  M
        ANDT PIN_
        IFZ  FREE2
        GET  M
        ADDT -PIN_
FREE2   = HERE
        SETBYTE X,1
FREE3   = HERE
        BYTE X,1
        IFZ  FREE4
        PUT  R0
FREE4   = HERE
        BYTE X,0                ; on to the next block. (A page is full of blocks, so the last one's end is 0 again)
        ADDC X
        PUT  X
        IFNZ FREE1
        GET  R0
        IFNZ FREE5
        GET  X+1
        IFEQ DBTOP-1,FREE5      ; (but the last one stays)
        INCB DBPAGE             ; nothing in it is, nor was in the pages below it: they are given back. Now names can grow into them
        PUT  DBLOW
FREE5   = HERE
        INCB X+1
        IFNE DBTOP,FREE1
        BACK

DIGIT   = HERE
        PUT  Q0                 ; R = R * RADIX + T. (MUL adds to what is in Q)
        SETB Q1,0
        MOV  Q2,ZERO
        MOV  L0,ZERO
        MOV  L2,ZERO
        GET  RADIX
        PUT  L0
        NATIVE MUL,MUL1
        MOV  R0,Q0
        MOV  R2,Q2
        BACK
; ============================================================
;  Power-on. Nobody needs this afterwards, so it lies where the heap will be, beside the text that it reads
; ============================================================
        AT   BOOTPG
PG = HERE
; ---- BOOT. First the text has the names. After each there is a digit: how many arguments it has, and 5 more if BOOTTAB says where its code is
K_BOOT  = HERE
        MOV  KHEAD,ZERO         ; (and KTAIL)
        MOV  LINE,ZERO
        INCB LINE
        MOV  DBAT,ZERO
        SETB DBPAGE,DBTOP-1
        MOV  GONE,DBAT          ; (and DBLOW is DBPAGE)
        MOV  SYMEND,ZERO        ; = SYMS
        INCB SYMEND+1
        DO   K_CLEAN
        SETB TRACE,0
        SETB SMODE,2
        SETB SYSF,$80
        SETB SRC,<LIBTEXT
        SETB SRC+1,>LIBTEXT
        SETB L0,<BOOTTAB        ; (L0 and L1: where BOOTTAB is read)
        SETB L0+1,>BOOTTAB
BOOT1   = HERE
        DO   BOOTN
        IFZ  BOOT4
        GET  CH
        ADDT -'0'
        PUT  AR
        IFLT 5,BOOT3
        ADDT -5
        PUT  AR
        DO   INTERA
        GET  W                  ; byte 5 of the symbol, and the two after it
        ANDT $F8
        ADDT 5
        PUT  W
        FETCH X,L0
        ADDW L0,2
        IFLT >CORE,BOOT2        ; (T = the high half)
        SETB T,@P_CORE          ; an address: it is in the core
        SETBYTE W,0
        ADDW W,1
        STORE W,X
        GO   BOOT1
BOOT2   = HERE                  ; a place, and a number that belongs to it
        STORE W,X
        GO   BOOT1
BOOT3   = HERE
        DO   INTERA
        GO   BOOT1
; ---- then the operators. Their digit is 1 if a new group starts: the next two bytes of BOOTTAB are how loosely those bind, and their type
BOOT4   = HERE
        DO   BOOTN
        IFZ  BOOT6
        GET  CH
        IFEQ '0',BOOT5
        FETCH L2,L0
        ADDW L0,2
BOOT5   = HERE
        DO   INTERN
        MOV  TV,W
        MOV  R0,L2
        DO   SETOP
        GO   BOOT4
BOOT6   = HERE
BOOT7   = HERE                  ; the library is read as a file is. While it is, $ is a letter: so its own names need no quotes
        SETB D,'$'
        SETB T,CK_LOW
        TO   D,CLASS
BOOT8   = HERE
        DO   READ
        WSYM S_EOF,BOOT9
        PUTARG 1
        SETB Y,0
        SETB Y+1,>ARGS
        DO   CLAUSE
        SETB L3,0
        DO   ADDCL
        SETB H,0
        SETB H+1,>HEAP
        GO   BOOT8
BOOT9   = HERE
        SETB D,'$'
        SETB T,CK_SYM
        TO   D,CLASS
        GOFAR K_HELP
BOOTN   = HERE                  ; a name goes into TBUF, up to the digit after it, which is CH. T = 0: there is no name
        SETB D,1
BOOTN1  = HERE
        GETCH
        KIND
        IFEQ CK_DIGIT,BOOTN2
        DO   ADDCH
        GO   BOOTN1
BOOTN2  = HERE
        GET  D
        ADDT -1
        SETB N,0
        TO   N,TBUF
        BACK
; ============================================================
;  Power-on, its last part: the page that says how this works, if the card has its text and Esc is the first key. This does what
;  banks/shared/start.asm does, and the text is of the same kind: that file tells what ~ and | mean. Written in the core it is half as long,
;  for GETCH reads files already. And it lies where the heap will be, so nothing of it is left when Prolog runs
; ============================================================
        AT   BOOTPG-256
PG = HERE
K_HELP  = HERE
        DO   HELLO
        SETB SMODE,0            ; the library is read: so POLL takes keys
        SETB Y,1                ; the text's name goes to where a file's name is looked for
        SETB Y+1,>TBUF
        SETB S,<HNAME
        SETB S+1,>HNAME
        SETB N,11
        COPYB
        NATIVE SDMNT,SDMNT
        SETB C2,F_TXT           ; the card has started, and its folder PL was there. Now the folder TXT. (When Prolog starts the card, it is PL again)
        NATIVE SDMNT,SDDIR
        DO   FINDF
        IFNZ HELP9              ; no text
        DO   OPENF
        DO   HSHOW              ; the line with "Esc"
        IFEQ 27,HNEXT
        DECB KHEAD              ; it was another key: that is given back, and nobody can tell that there was anything here
        GO   HOUT
HNEXT   = HERE                  ; the next screen begins on a new line. If not, that was the last one
        GETCH
        IFNE 13,HOUT
        DO   HSHOW
        IFEQ 27,HOUT
        IFLT '0',HNEXT          ; Space or Enter
        GO   HTRY
HFIND   = HERE                  ; any other key, M: look for ~ and this key
        GETCH
        IFZ  HOUT               ; the text's end: there is no such number
        IFNE '~',HFIND
HTRY    = HERE
        GETCH
        SUBC M
        IFNZ HFIND
        GETCH                   ; (the space behind the number)
HTYPE   = HERE                  ; what stands there goes to where the typed keys wait
        GETCH
        IFEQ 13,HOUT
        IFNE '|',HTYPE1
        SETB T,13
HTYPE1  = HERE
        TO   KTAIL,KBUF
        INCB KTAIL
        GO   HTYPE
HOUT    = HERE
        DO   HELLO
HELP9   = HERE
        GOFAR K_TOP
HELLO   = HERE
        SETB COL,0
        SETB T,<M_HELLO
        NATIVE PSTR,PSTR
        BACK
HSHOW   = HERE                  ; the text up to the next ~ goes to the screen. Then T = M = the next key, and the screen is clean
        GETCH
        IFEQ '~',HSHOW1
        NATIVE EMIT,EMIT
        GO   HSHOW
HSHOW1  = HERE
        NATIVE GETKEY,GETKEY
        PUT  M
        SAY  27
        SAY  'c'
        GET  M
        BACK
HNAME   = HERE
        TEXT "PROLOG.TXT\0"
