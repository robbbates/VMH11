; ============================================================
;  The compiler, in short instructions
;
;  short.asm says what they are. This lies in RAM from SHORTS on. It is in LIBRARY.IM, and not in the ROM.
;  What is done for every letter is machine code, in smalltalk.asm: TOKEN, FIND, NAMED, SAME, DECLARE, OUT and what they call.
;
;  Two that begin machine code's part again when all is done: RUNLINE, a typed line runs, and COMPILED, a method is there.
; ============================================================
        CARD SHORTS
        STI  #VERSNO            ; (so CARDSUM, which goes over all this, says too whether the codes and the errors are the same)

; ============================================================
;  A whole text
; ============================================================
; ---- TXT = where it is, CLS = whose method it is, LINEQ = LINEBLOCK if it is a typed line. The codes are in CBUF then, and OP is how many
COMP    = HERE
        LDN  >CTAB
        NATAT FORGET,WIPE
        SET  PASS,0
COMP2   = HERE                  ; (the stack begins anew: so it does not matter whether one comes here by DO or by GO)
        SET  CSP,CSTK
        MOV  SRC,TXT
        MOV  SRC+1,TXT+1
        SET  VP,V_END
        SET  VNEXT,2            ; (self is 0, and ^ is 1)
        SET  OP,0
        ST   KP
        ST   CUR
        ST   PN
        ST   FNS
        ST   HARGS
        ST   PF
        ST   PT
        LD   LINEQ
        IFIS 0,COMP4
        TOK
        IFNOT 0,COMP1
        CODEAT REPL             ; an empty line
COMP1   = HERE
        LDN  1
        DO   WHOLE
COMP3   = HERE
        LD   TK
        IFIS 0,COMP5
        FAIL READ
COMP5   = HERE
        LD   FNS                ; are there blocks? Then once more
        IFIS 0,COMP9
        LD   PASS
        IFNOT 0,COMP9
        SET  PASS,1
        FAR  COMP2
COMP9   = HERE
        LD   LINEQ
        IFIS 0,COMP11
        CODEAT RUNLINE
COMP11  = HERE
        FAR  KEEPIT

; ---- A method begins with what it answers to: at: i put: x
COMP4   = HERE
        MOV  QF,SRC             ; (to read the word again)
        MOV  QO,SRC+1
        TOK
        IFLESS $80,COMP6
        LD   PN                 ; an operator. (Behind an argument it is a |, or wrong)
        IFNOT 0,COMP7
COMP8   = HERE
        LD   LEN
        PLUS KP
        ST   KP
        TOK
        LDN  $80
        PLUS PN
        NAT  DECLARE
        INCR PN
        GO   COMP4
COMP6   = HERE
        IFIS T_KEY,COMP8
        IFNOT T_NAME,COMP7
        LD   PN
        IFNOT 0,COMP7
        MOV  KP,LEN             ; a name alone
        MOV  QF,SRC
        MOV  QO,SRC+1
COMP7   = HERE
        LD   KP
        IFNOT 0,COMP10
        FAIL READ
COMP10  = HERE
        ST   X
        LDN  0
        PUT  KTXT
        DO   SELNO
        MOV  MS,S
        MOV  MS+1,P
        SET  KP,0
        MOV  HARGS,PN
        MOV  SRC,QF
        MOV  SRC+1,QO
        TOK
        LDN  0
        DO   WHOLE
        FAR  COMP3

; ---- The codes become a method, the first of its message's: so it is found before an old one of the same class
KEEPIT  = HERE
        LD   OP
        ADDN 7                  ; (its 6 bytes, and an even number)
        HALVE
        PLUS T
        NAT  STAY
        MOV  ML,WL
        MOV  MH,WH
        MOV  VL,MS              ; V = where the message's chain begins: the low half, and a page further on the high one
        LD   MS+1
        PLUS T
        ADDN >SELS
        ST   VH
        LDN  0
        NAT  CFIELD
        MOV  RL,WL
        INCR VH
        LDN  0
        NAT  CFIELD
        MOV  RH,WL
        MOV  WL,ML
        MOV  WH,MH
        LD   CLS
        NAT  STOW
        LD   RL                 ; the next one is the one that was the first
        NAT  STOW
        LD   RH
        NAT  STOW
        LDN  TEXTPOS            ; where its text is on the card. The library has put that in page 0
        GET  0
        NAT  STOW
        LDN  TEXTPOS+1
        GET  0
        NAT  STOW
        LDN  TEXTPOS+2
        GET  0
        NAT  STOW
        NAT  CODES
        MOV  WL,VL              ; the chain begins with it now
        MOV  WH,VH
        LD   MH
        NAT  STOW
        MOV  WL,VL
        LD   VH
        SUBN 1
        ST   WH
        LD   ML
        NAT  STOW
        CODEAT COMPILED

; ---- S and P = the number of the message whose name stands in KTXT from T on
SELNO   = HERE
        ST   Y
        GET  KTXT               ; no message begins with a capital: that is a name for a thing, and here is none wanted
        SUBN 'A'
        IFLESS 26,SELNO1
        LD   Y
        NAT  NAMED
        NAT  NUMB
        OK
SELNO1  = HERE
        FAIL READ
; ---- T = the number of that message if it is one of the first 255, or 0. Nothing is made
SELQ    = HERE
        NAT  FIND
        LD   WH
        IFIS 0,SELQ1
        NAT  NUMOF
        IFNOT 0,SELQ2
        LD   RL
SELQ1   = HERE
        OK
SELQ2   = HERE
        LDN  0
        OK

; ============================================================
;  Codes
; ============================================================
; ---- The code T, or the same as PU or ST: LIVE says which
LIVEC   = HERE
        PLUS LIVE
        EMIT1
        OK
; ---- One more jump, T. EL = where its distance stands, and there QF, the row of jumps that it joins, for now
JUMP    = HERE
        EMIT1
        BYTE QF
        LD   OP
        SUBN 1
        ST   EL
        OK
JFALSE  = HERE                  ; a comparison, T, and its jump
        EMIT1
        SET  QF,0
        LDN  O_JF
        GO   JUMP
; ---- Back to the place T: the end of a loop
LOOPED  = HERE
        ST   Z
        NAT  ARRIVE             ; (what waits comes to here and not behind the code)
        LD   Z
        MINUS OP
        ST   Z
        EMITS O_BACK
        LD   Z
        BYTE1
        OK
; ---- What stands behind the place T up to here is so long: that goes to T
LENGTH  = HERE
        ST   X
        LD   OP
        MINUS X
        SUBN 1
        PUT  CBUF
        OK

; ---- A variable's place in the frame, T: LD, PU or ST, as LIVE says
SLOTC   = HERE
        ST   Z
        ADDN 5                  ; from -5 to 6 there is a code for each
        IFLESS 12,SLOTC1
        ALSO O_LDSX
        LD   Z
        BYTE1
        OK
SLOTC1  = HERE
        ADDN O_LDS_M5
        GO   LIVEC
; ---- What VK and VD name goes into V, or V into it: as LIVE says
ACCESS  = HERE
        LD   VK
        IFIS 0,ACCVAR
        IFIS 1,ACCGLO
        IFIS 2,ACCFLD
        LD   VD                 ; nil, true or false
        ADDN 1
        GO   LIVEC
ACCGLO  = HERE
        ALSO O_LDG
        LD   VD
        BYTE1
        OK
ACCVAR  = HERE
        MOV  VE,VD
        GO   VARC
ACCFLD  = HERE
        LD   CUR
        IFNOT 0,ACCFLD2
        LD   VD                 ; a field of self
        IFLESS 4,ACCFLD4
ACCFLD1 = HERE
        ALSO O_LDIX
        LDN  $FF
        MINUS PN
        BYTE1
        LD   VD
        BYTE1
        OK
ACCFLD4 = HERE
        LD   PN
        IFLESS 3,ACCFLD5
        GO   ACCFLD1
ACCFLD5 = HERE
        PLUS T
        PLUS T
        PLUS VD
        ADDN O_LDI0_0
        FAR  LIVEC
ACCFLD2 = HERE                  ; inside a block: self first, and then the field of what is in V
        SET  NL,O_FGET
        LD   LIVE
        IFNOT 88,ACCFLD3
        SET  NL,O_FPUT
        SET  LIVE,44
ACCFLD3 = HERE
        SET  VE,V_SELF
        DO   VARC
        LD   NL
        EMIT1
        LD   VD
        BYTE1
        OK
; ---- The same for the variable whose entry is at VE
VARC    = HERE
        DO   ENTRY
        MINUS CUR               ; (T is whose it is)
        IFNOT 0,VARC1
        LD   VNO                ; its own: on the stack, if no block shares it. (And self always is: it never changes)
        IFIS 0,VARC0
        GET  IDX
        IFNOT 0,VARC3
VARC0   = HERE
        DO   SLOTNO
        FAR  SLOTC
VARC1   = HERE                  ; what a block uses of what is around it is shared from now on
        LD   VNO
        GET  IDX
        IFNOT 0,VARC3
        LD   VFN
        ADDN NSH
        ST   X
        GET  CTAB
        ADDN 1
        PUT  CTAB
        ST   Y
        MOV  X,VNO
        LD   Y
        PUT  IDX
VARC3   = HERE                  ; how many rows out? Every block on the way there needs a row, and has one of its own if it shares something
        SET  NH,0
        LD   CUR
VARC4   = HERE
        ST   Y
        MINUS VFN
        IFIS 0,VARC6
        LD   Y
        ADDN USES
        ST   X
        LDN  1
        PUT  CTAB
        LD   Y
        ADDN NSH
        GET  CTAB
        IFIS 0,VARC5
        INCR NH
VARC5   = HERE
        LD   Y
        ADDN PAR
        GET  CTAB
        GO   VARC4
VARC6   = HERE
        LD   VNO
        GET  IDX
; ---- The variable number T of the row NH rows out
ROWC    = HERE
        ST   Z
        IFLESS 4,ROWC2
ROWC1   = HERE
        ALSO O_LDEX
        BYTE NH
        LD   Z
        BYTE1
        OK
ROWC2   = HERE
        LD   NH
        IFLESS 2,ROWC3
        GO   ROWC1
ROWC3   = HERE                  ; 1 to 3 of the first two have a code each
        PLUS NH
        PLUS NH
        PLUS Z
        ADDN O_LDE0_1-1
        FAR  LIVEC
; ---- VNO, VSL, VFN and T = what the entry at VE says
ENTRY   = HERE
        LD   VE
        ADDN 1
        GET  VARS
        ST   VNO
        LD   VE
        ADDN 2
        GET  VARS
        ST   VSL
        LD   VE
        ADDN 3
        GET  VARS
        ST   VFN
        OK
; ---- T = the place VSL of an entry, as the frame counts. Self and the arguments lie before FP, and how far depends on how many there
;      are. That is not known when they are read: so they have $7F and $80 up, and here it is put right
SLOTNO  = HERE
        LD   VSL
        IFLESS $7F,SLOTNO1
        ADDN $80
        MINUS PN
SLOTNO1 = HERE
        OK

; ============================================================
;  Names
; ============================================================
; ---- What is the name that stands in KTXT at KP? VK and VD = that. The last entry of the table that has it counts
MEANT   = HERE
        SET  VK,$FF
        SET  VE,0
MEANT1  = HERE
        NAT  SAME
        IFNOT 0,MEANT3
        MOV  VD,VE
        SET  VK,0
MEANT3  = HERE
        LD   Z
        PLUS VE
        ST   VE
        MINUS VP
        IFNOT 0,MEANT1
        LD   VK
        IFNOT 0,MEANT7
        MOV  VE,VD
        DO   ENTRY
        IFNOT $FF,MEANT9
        MOV  VD,VSL             ; nobody's: super, or nil, true or false
        SET  VK,3
        LD   VSL
        IFNOT $7F,MEANT9
        SET  VK,0
        SET  VD,V_SELF
        SET  SUP,1
MEANT9  = HERE
        OK
MEANT8  = HERE
        LD   KP
        NAT  NAMED
        NATAT NUMB,GLOBNUM
        MOV  VD,S
        SET  VK,1
        OK
UNKNOWN = HERE                  ; nobody's. In a typed line it may be the user's own: d <- Dog new makes it, and it stays. In a method it is a slip of the finger
        LD   LINEQ
        IFIS 0,UNKN1
        LD   KP                 ; it is a global then. But the number behind the name d is that of the message d, so it gets a name that no text can have:
        ST   X                  ;   D and a blank behind it. (With a capital, so all else takes it for a global's name)
        GET  KTXT
        SUBN 32
        PUT  KTXT
        LD   KP
        PLUS LEN
        ST   X
        LDN  32
        PUT  KTXT
        INCR X
        LDN  0
        PUT  KTXT
        LD   TK
        IFIS T_SET,MEANT8       ; (it is given a value)
        LD   KP
        NAT  FIND
        LD   WH
        IFNOT 0,MEANT8
UNKN1   = HERE
        FAIL UNKNOWN
MEANT7  = HERE
        LD   KP                 ; with a capital it is a global
        GET  KTXT
        SUBN 'A'
        IFLESS 26,MEANT8
        LD   KP                 ; or else a field of self: is its name in the class's list, or in one above it?
        NAT  FIND
        LD   WH
        IFIS 0,UNKNOWN
        NAT  WPLUS4
        MOV  RL,WL
        MOV  RH,WH
        LD   CLS
FIELD1  = HERE
        ST   K
        IFIS 0,UNKNOWN
        NAT  GLOBV
        LDN  10                 ; its class's list of names: an Array, or nil
        NAT  CFIELD
        IFIS 0,FIELD5
        NAT  WTOV
        LDN  0                  ; that one's class and size: T = the size
        NAT  CFIELD
        HALVE
        ST   CNT                ; (without the collector's mark now)
FIELD2  = HERE
        LD   CNT                ; the last one first
        IFIS 0,FIELD5
        PLUS T
        NAT  CFIELD
        LD   WL
        MINUS RL
        IFNOT 0,FIELD3
        LD   WH
        MINUS RH
        IFIS 0,FIELD6
FIELD3  = HERE
        DECR CNT
        GO   FIELD2
FIELD5  = HERE
        LD   K
        GET  SUPER
        GO   FIELD1
FIELD6  = HERE                  ; found: its number is its place here, and all that the class above has come before
        LD   CNT
        SUBN 1
        ST   VD
        SET  VK,2
        LD   K
        GET  SUPER
        IFIS 0,MEANT6
        NAT  GLOBV
        LDN  8                  ; (its instanceSize)
        NAT  CFIELD
        LD   WL
        HALVE
        PLUS VD
        ST   VD
MEANT6  = HERE
        OK
; ---- :a :b |. Each is a variable. CNT = how many. PBASE = $80: they are a real block's arguments, and 0: they get places as temporaries do
PARAMS  = HERE
        SET  CNT,0
PARAMS1 = HERE
        LD   TK
        IFNOT ':',PARAMS3
        TOK
        LD   PBASE
        IFIS 0,PARAMS2
        PLUS CNT
        NAT  DECLARE
        GO   PARAMS4
PARAMS2 = HERE
        LD   NSL
        NAT  DECLARE
        INCR NSL
PARAMS4 = HERE
        INCR CNT
        TOK
        GO   PARAMS1
PARAMS3 = HERE
        LD   CNT
        IFIS 0,PARAMS5
        LD   TK
        IFIS ']',PARAMS5
        IFIS $FC,PARAMS6        ; (the |)
        FAIL READ
PARAMS6 = HERE
        TOK
PARAMS5 = HERE
        OK
; ---- | a b |
TEMPV   = HERE
        LD   TK
        IFNOT $FC,PARAMS5
TEMPV1  = HERE
        TOK
        IFIS $FC,PARAMS6
        LD   NSL
        NAT  DECLARE
        INCR NSL
        GO   TEMPV1

; ============================================================
;  Messages and tests
; ============================================================
; ---- The message S and P, of NARG arguments, is sent to what stands before them
MESSAGE = HERE
        LD   SUP
        IFIS 0,MSG0
        LDN  O_SUPER
        DO   MSGANY
        LD   CLS
        GET  SUPER
        BYTE1
        SET  SUP,0
        OK
MSG0    = HERE
        LD   P
        IFNOT 0,MSG3
        LD   S
        IFLESS S_SUB+1,MSG1
        IFLESS S_VALUE2+1,MSG2
        GO   MSG3
MSG1    = HERE                  ; + and - with a number that is written there, up to 127, have a shorter one
        LD   LASTC
        SUBN O_PU0
        IFLESS 3,MSG5
        LD   LASTC
        IFNOT O_PUB,MSG2
        LD   OP
        SUBN 1
        GET  CBUF
        IFLESS $80,MSG6
MSG2    = HERE                  ; the commonest have a code of their own
        LD   S
        ADDN O_ADD-S_ADD
        EMIT1
        OK
MSG5    = HERE                  ; (the number as a value is twice it, and 1. What is added is twice it)
        PLUS T
        ST   Z
        LD   OP
        SUBN 1
        GO   MSG7
MSG6    = HERE
        PLUS T
        ST   Z
        LD   OP
        SUBN 2
MSG7    = HERE
        ST   OP
        LD   S
        ADDN O_ADDB-S_ADD
        EMIT1
        LD   Z
        BYTE1
        OK
MSG3    = HERE
        LD   P
        IFLESS 2,MSG8
MSG4    = HERE
        LDN  O_SENDX
MSGANY  = HERE
        EMIT1
        BYTE NARG
        BYTE P
        LD   S
        BYTE1
        OK
MSG8    = HERE
        LD   NARG
        IFLESS 4,MSG9
        GO   MSG4
MSG9    = HERE
        PLUS T
        PLUS P
        ADDN O_SEND0_0
        EMIT1
        LD   S
        BYTE1
        OK

; ---- A test, for ifTrue: and the like. V holds the answer. Q = 0: go on if it is true, and 1: go on if it is false. EL = the jump that is taken
;      if it is not so. Its codes leave nil in V. TESTK leaves the answer there, for and: and or:.
;      What stood before may be an and: or an or:, whose own jumps are waiting. Those that were taken for the same reason join this one:
;      `a and: [b]` jumps away if a is false, so ifTrue: jumps from there straight past its block. The others come to behind it
TESTK   = HERE
        SET  KEEP,2
        GO   TEST1
TEST    = HERE
        SET  KEEP,0
TEST1   = HERE
        MOV  QF,PF
        MOV  QO,PT
        LD   Q
        IFIS 0,TEST2
        MOV  QF,PT              ; the other way round
        MOV  QO,PF
TEST2   = HERE
        SET  PF,0
        ST   PT
        LD   KEEP
        IFNOT 0,TEST5
        LD   LASTC              ; isNil and its jump are one code,
        IFIS O_ISNIL,TEST3
        IFIS O_NOTNIL,TEST4
        SUBN O_LT               ; and so are a comparison and its jump, if it is JF
        IFLESS 7,TEST9
        GO   TEST5
TEST9   = HERE
        LD   Q
        IFNOT 0,TEST5
        LD   OP
        SUBN 1
        ST   X
        LD   LASTC
        ADDN O_JNLT-O_LT
        PUT  CBUF
TEST5   = HERE
        LDN  O_JF
        PLUS Q
        PLUS KEEP
        GO   TEST6
TEST3   = HERE
        DECR OP
        LD   Q
        ADDN O_JNIL
        GO   TEST6
TEST4   = HERE
        DECR OP
        LDN  O_JNIL+1
        MINUS Q
TEST6   = HERE
        DO   JUMP
        LD   KEEP
        IFNOT 0,TEST8
        LD   QF                 ; those that joined it leave nil too: JFK becomes JF, and JTK JT
TEST7   = HERE
        IFIS 0,TEST8
        SUBN 1
        ST   X
        GET  CBUF
        SUBN 2
        PUT  CBUF
        LD   X
        ADDN 1
        GET  CBUF
        GO   TEST7
TEST8   = HERE
        LD   QO
        NAT  FIX
        OK

; ============================================================
;  Expressions
; ============================================================
; ---- An expression. Its value comes into V. T = how much of one:
;      0 a single thing: a name, a number, (an expression), a block       2 and operators: 3 + x size
;      1 and messages without arguments: x size                           3 all of it, with messages that have arguments, ; and <-
EXPR    = HERE
        ST   Y
        SAVE LEVEL
        MOV  LEVEL,Y
        LD   CSP
        IFLESS NESTMAX,EXPR2
        FAIL NESTED
EXPR2   = HERE
        LD   TK
        IFNOT T_SET,EXPR1
        LD   LEVEL              ; (not in the middle of one: 3 + x <- 4 is a mistake)
        IFNOT 3,EXPR1
        SET  SUP,0              ; x <- ..
        DO   MEANT
        LD   VK
        IFIS 3,GIVE             ; (nil, true and false are not to be changed,
        IFNOT 0,SETTO
        LD   SUP                ;   and super, self and arguments neither)
        IFNOT 0,GIVE
        LD   VSL
        IFLESS $7F,SETTO
GIVE    = HERE
        FAIL GIVE
SETTO   = HERE
        SAVE VK
        SAVE VD
        TOK
        LDN  3
        DO   EXPR
        BACK VD
        BACK VK
        SET  LIVE,88
        DO   ACCESS
        SET  RCV,0
EXPR9   = HERE
        BACK LEVEL
        OK

; ---- The thing that it begins with
EXPR1   = HERE
        SET  RCV,0
        ST   SUP
        DO   LITERAL
        IFNOT 0,EXPR3
        FAR  EXTAIL
EXPR3   = HERE
        LD   TK
        IFIS T_NAME,EXNAME
        IFIS T_ARR,EXARR
        IFIS '(',EXPAR
        IFIS '[',EXBLK
        IFIS $BC,EXPRIM         ; (the < of a primitive)
EXREAD  = HERE
        FAIL READ
EXPRIM  = HERE                  ; <number things>
        TOK
        IFNOT T_INT,EXREAD
        LD   VL                 ; (the number is twice it, and 1)
        HALVE
        ADDN PRIM
        SAVE T
        TOK
        SET  NARG,0
EXPRIM1 = HERE
        LD   TK
        IFIS $BE,EXPRIM2        ; (the >)
        SAVE NARG
        LDN  0
        DO   EXPR
        BACK NARG
        INCR NARG
        SET  LIVE,44
        GO   EXPRIM1
EXPRIM2 = HERE
        LD   NARG
        IFNOT 0,EXPRIM3
        ALSO O_LDNIL            ; none: nil stands for it
EXPRIM3 = HERE
        BACK T
        EMIT1
        SET  RCV,0
        GO   EXNEXT
EXNAME  = HERE
        DO   MEANT
        DO   ACCESS
        GO   EXNEXT
EXPAR   = HERE
        TOK
        LDN  3
        DO   EXPR
        LD   TK
        IFNOT ')',EXREAD
        GO   EXNEXT
EXARR   = HERE
        DO   ARRAY
        GO   EXTAIL
EXBLK   = HERE
        LD   LEVEL              ; [ - the condition of a loop?
        IFNOT 3,EXBLK1
        DO   AHEAD
        IFIS 0,EXBLK1
        FAR  LOOP
EXBLK1  = HERE
        DO   BLOCK
        SET  RCV,0
        ST   LASTC
        GO   EXTAIL
EXNEXT  = HERE
        TOK

; ---- What comes behind it. First messages without arguments
EXTAIL  = HERE
        LD   LEVEL
        IFIS 0,EXDONE
EXUN    = HERE
        LD   TK
        IFNOT T_NAME,EXBIN
        MOV  RCV,OP
        LD   KP
        DO   SELNO
        TOK
        SET  NARG,0
        DO   MESSAGE
        GO   EXUN
EXDONE  = HERE
        BACK LEVEL
        OK
; ---- Then operators
EXBIN   = HERE
        LD   LEVEL
        IFIS 1,EXDONE
EXBIN1  = HERE
        LD   TK
        IFLESS $80,EXKEY
        MOV  RCV,OP
        LD   KP
        DO   SELNO
        SAVE S
        SAVE P
        SAVE SUP
        SAVE RCV
        TOK
        SET  LIVE,44
        LDN  1
        DO   EXPR
        BACK RCV
        BACK SUP
        BACK P
        BACK S
        SET  NARG,1
        DO   MESSAGE
        GO   EXBIN1
; ---- Then one message with arguments. Its name is put together from its parts
EXKEY   = HERE
        LD   LEVEL
        IFIS 2,EXDONE
        LD   TK
        IFIS T_KEY,EXKEY4
        FAR  EXCAS
EXKEY4  = HERE
        SAVE SUP
        SAVE OP
        SAVE KB
        MOV  KB,KP
        SET  NARG,0
EXKEY1  = HERE                  ; one of those that are written out as jumps, if a block follows?
        LD   KB
        DO   SELQ
        ST   INL
        SUBN S_IFTRUE
        IFLESS 6,EXKEY2
        SET  INL,0
EXKEY2  = HERE                  ; the next part's place is behind this one
        LD   LEN
        PLUS KP
        ST   KP
        TOK
        LD   INL
        IFIS 0,EXKEY3
        LD   TK
        IFNOT '[',EXKEY3
        FAR  INLINE
EXKEY3  = HERE
        SAVE NARG
        SET  LIVE,44
        LDN  2
        DO   EXPR
        BACK NARG
        INCR NARG
        LD   TK
        IFIS T_KEY,EXKEY1
        MOV  X,KP
        LDN  0
        PUT  KTXT
        MOV  KP,KB
        DO   SELNO
        BACK KB
        BACK RCV
        BACK SUP
        DO   MESSAGE
; ---- Then ; and one more message to the thing that the last one was sent to. That thing has to be kept: a DUP goes in where it had been
;      worked out, and what stands behind it moves up. After the message a POP brings it back
EXCAS   = HERE
        LD   TK
        IFIS $3B,EXCAS4
        BACK LEVEL
        OK
EXCAS4  = HERE
        LD   RCV
        IFIS 0,EXCAS5
        EMITS O_POP
        MOV  X,OP
EXCAS1  = HERE                  ; the byte before X goes to X, until X is there
        LD   X
        MINUS RCV
        IFIS 0,EXCAS2
        LD   X
        SUBN 1
        GET  CBUF
        PUT  CBUF
        DECR X
        GO   EXCAS1
EXCAS2  = HERE
        LDN  O_DUP
        PUT  CBUF
        INCR OP
        IFIS LONGEST,EXCAS6
        SET  RCV,0
        TOK                     ; (behind a ; there has to be a message)
        IFLESS $80,EXCAS3
        FAR  EXBIN1
EXCAS3  = HERE
        SUBN T_NAME
        IFLESS 2,EXCAS7
EXCAS5  = HERE
        FAIL READ
EXCAS6  = HERE
        FAIL LONG
EXCAS7  = HERE
        FAR  EXUN

; ---- A number, a character, a name with # or a text, if it is one: T = 0. (LIVE says LD or PU)
LITERAL = HERE
        LD   TK
        IFIS T_INT,LIT1
        IFIS T_CHAR,LIT4
        IFIS T_SYM,LIT5
        IFIS T_STR,LIT6
        IFIS T_BIG,LIT14
        IFIS $AD,LIT0           ; (the -)
        LDN  1
        OK
LIT0    = HERE                  ; - and a number
        TOK
        IFIS T_INT,LIT9
        IFIS T_BIG,LIT15
        FAIL READ
LIT14   = HERE                  ; a long number: #20000 asInteger. And - before it: #20000 asInteger negated
        DO   LONG
        FAR  LITEND
LIT15   = HERE
        DO   LONG
        EMITS O_SEND0_0
        LDN  S_NEGATED
        BYTE1
        FAR  LITEND
LIT9    = HERE
        LDN  2                  ; the value of n below 0 is 1 - 2n, and V is 2n + 1. So it is 2 - V, and that borrows unless VL is 1
        MINUS VL
        ST   VL
        IFIS 1,LIT10
        LDN  $FF
LIT11   = HERE
        MINUS VH
        ST   VH
LIT1    = HERE                  ; 0, 1 and 2 have a code each, up to 255 it is one byte, and the rest are two
        LD   VL
        HALVE
        ST   Z
        LD   VH
        IFIS 0,LIT2
        IFIS 1,LIT3
        LDN  O_LDW
        GO   LITW
LIT10   = HERE
        LDN  0
        GO   LIT11
LIT2    = HERE
        LD   Z
        IFLESS 3,LIT12
        GO   LIT13
LIT12   = HERE
        ADDN O_LD0
        DO   LIVEC
        GO   LITEND
LIT3    = HERE                  ; (128 to 255)
        LD   Z
        ADDN $80
        ST   Z
LIT13   = HERE
        ALSO O_LDB
        BYTE Z
        GO   LITEND
LIT4    = HERE
        ALSO O_LDCHR
        BYTE VL
        GO   LITEND
LIT5    = HERE
        DO   SYMC
        GO   LITEND
LIT6    = HERE                  ; its characters go into the codes as they are read
        ALSO O_LDSTR
        SAVE OP
        BYTE1
LIT7    = HERE
        NAT  STRCH
        IFIS 0,LIT8
        BYTE CH
        NAT  STEP
        GO   LIT7
LIT8    = HERE
        BACK T
        DO   LENGTH
        GO   LITEND
LITW    = HERE                  ; a code and the two bytes of V
        DO   LIVEC
        BYTE VL
        BYTE VH
LITEND  = HERE
        TOK
        LDN  0
        OK
LONG    = HERE
        DO   SYMC
        EMITS O_SEND0_0
        LDN  S_ASINTEGER
        BYTE1
        OK
; ---- The name at KP, as a thing
SYMC    = HERE
        LD   KP
        NAT  NAMED
        NAT  WPLUS4
        ALSO O_LDSYM
        BYTE WL
        LD   WH
        BYTE1
        OK

; ---- #(1 $a abc (2 3))
ARRAY   = HERE
        LD   CSP
        IFLESS NESTMAX,ARRAY6
        FAIL NESTED
ARRAY6  = HERE
        TOK
        SET  NARG,0
ARRAY1  = HERE
        LD   TK
        IFIS ')',ARRAY9
        SAVE NARG
        DO   LITERAL
        IFIS 0,ARRAY5
        LD   TK
        IFIS '(',ARRAY4
        IFIS T_ARR,ARRAY4
        IFIS 0,ARRAY7
        IFLESS T_KEY+1,ARRAY10  ; an operator, a name or a part of a message is a name here, but for nil, true and false
        IFLESS $80,ARRAY7
ARRAY10 = HERE
        SET  VE,0
ARRAY2  = HERE                  ; (those three are the first in the table of variables)
        NAT  SAME
        IFIS 0,ARRAY3
        LD   Z
        PLUS VE
        ST   VE
        IFNOT V_SUPER,ARRAY2
        DO   SYMC
        TOK
        GO   ARRAY5
ARRAY7  = HERE
        FAIL READ
ARRAY3  = HERE
        DO   ENTRY
        LD   VSL
        ADDN 1
        DO   LIVEC
        TOK
        GO   ARRAY5
ARRAY4  = HERE
        DO   ARRAY
ARRAY5  = HERE
        BACK NARG
        INCR NARG
        SET  LIVE,44
        GO   ARRAY1
ARRAY9  = HERE
        LD   NARG
        IFNOT 0,ARRAY8
        ALSO O_LDNIL
ARRAY8  = HERE
        EMITS O_ARR
        BYTE NARG
        TOK
        OK

; ============================================================
;  Statements and blocks
; ============================================================
; ---- Statements, up to a ] or the end. STM = what the last one was: 0 there was none, 1 one with a value, 2 a ^
BODY    = HERE
        SET  STM,0
BODY1   = HERE
        SET  LIVE,0
        LD   TK
        IFIS 0,BODY9
        IFIS ']',BODY9
        IFIS '^',BODY3
        LDN  3
        DO   EXPR
        SET  STM,1
BODY2   = HERE
        LD   TK
        IFNOT '.',BODY9
        TOK
        GO   BODY1
BODY9   = HERE
        OK
BODY3   = HERE                  ; ^
        TOK
        LDN  3
        DO   EXPR
        SET  STM,2
        LD   CUR
        IFIS 0,BODY4
        SET  LIVE,44            ; in a block: the method's frame is a variable, named ^. NLR leaves by it
        SET  VE,V_WAY
        DO   VARC
        EMITS O_NLR
        BYTE HARGS
        GO   BODY2
BODY4   = HERE                  ; ^self has a code of its own: if all that there is is a load of self, that goes
        LD   PF
        IFNOT 0,BODY5
        LD   PT
        IFNOT 0,BODY5
        LD   PN
        PLUS LASTC
        IFNOT O_LDS_M1,BODY5
        LD   PN
        IFLESS 5,BODY6
BODY5   = HERE
        LDN  O_RET_0
BODY7   = HERE
        DO   ENDC
        GO   BODY2
BODY6   = HERE
        DECR OP
        LDN  O_RS_0
        GO   BODY7
; ---- The end of a method or a block: T = O_RET_0 or O_RS_0, and the code is that and PN. From 3 up it is one more code, and a byte
ENDC    = HERE
        ST   Z
        LD   PN
        IFLESS 3,ENDC1
        LD   Z
        ADDN 3
        EMIT1
        LD   PN
        BYTE1
        OK
ENDC1   = HERE
        PLUS Z
        EMIT1
        OK

; ---- All of a method, a block or a typed line behind its arguments. T = 1: it answers its last statement, and 0: self
WHOLE   = HERE
        SAVE T
        SAVE OP
        BYTE1                   ; (how many temporaries: known at the end)
        DO   BEGIN
        DO   TEMPV
        DO   BODY
        BACK X
        LD   NSL
        SUBN 2
        PUT  CBUF
        BACK Z
        LD   STM
        IFIS 2,WHOLE2           ; it has left already
        LD   Z
        IFNOT 0,WHOLE1
        LDN  O_RS_0
        GO   ENDC
WHOLE1  = HERE
        DO   VALUED
        LDN  O_RET_0
        GO   ENDC
; ---- No statement at all: then the value is nil
VALUED  = HERE
        LD   STM
        IFNOT 0,WHOLE2
        EMITS O_LDNIL
WHOLE2  = HERE
        OK
; ---- What has to happen first: if blocks share something of this one's, it gets a row for that. If it only uses what is around it, it needs that
BEGIN   = HERE
        SET  NSL,2
        LD   CUR
        ADDN NSH
        GET  CTAB
        IFIS 0,BEGIN5
        ST   CNT
        SET  NSL,3
        EMITS O_ENVNEW
        LD   CNT
        ADDN 1
        BYTE1
        LD   CUR
        IFIS 0,BEGIN1
        LDN  $FF
        MINUS PN
BEGIN1  = HERE
        BYTE1
        SET  VE,V_SELF          ; self, ^ and the arguments, as far as they are shared, are copied there
BEGIN2  = HERE
        DO   ENTRY
        MINUS CUR
        IFNOT 0,BEGIN4
        LD   VNO
        GET  IDX
        IFIS 0,BEGIN4
        SET  LIVE,0
        LD   VNO
        IFIS 1,BEGIN3
        DO   SLOTNO
        DO   SLOTC
        GO   BEGIN6
BEGIN5  = HERE
        LD   CUR
        ADDN USES
        GET  CTAB
        IFIS 0,WHOLE2
        SET  NSL,3
        EMITS O_ENVGET
        LDN  $FF
        MINUS PN
        BYTE1
        OK
BEGIN3  = HERE
        EMITS O_HOME
BEGIN6  = HERE
        SET  LIVE,88
        SET  NH,0
        LD   VNO
        GET  IDX
        DO   ROWC
BEGIN4  = HERE                  ; the next entry
        LD   VE
        GET  VARS
        PLUS VE
        ST   VE
        MINUS VP
        IFNOT 0,BEGIN2
        OK

; ---- A real block: a thing that can be kept, and asked for its value later. TK is its [
BLOCK   = HERE
        SAVE PN
        SAVE NSL
        SAVE CUR
        SAVE VP
        INCR FNS
        ADDN PAR
        ST   X
        LD   CUR
        PUT  CTAB
        MOV  CUR,FNS
        TOK
        SET  PBASE,$80
        DO   PARAMS
        MOV  PN,CNT
        ALSO O_LDBLK
        LD   CUR
        ADDN USES
        GET  CTAB
        IFIS 0,BLOCK1
        LDN  $80                ; it uses something of what is around it: so it needs the row of the one that makes it
BLOCK1  = HERE
        PLUS PN
        PLUS LINEQ              ; ($40: it is in a typed line)
        BYTE1
        SAVE OP
        BYTE1
        LDN  1
        DO   WHOLE
        BACK T                  ; its length
        DO   LENGTH
        BACK VP
        BACK CUR
        BACK NSL
        BACK PN
CLOSED  = HERE                  ; the ]
        LD   TK
        IFIS ']',CLOSED1
        FAIL READ
CLOSED1 = HERE
        TOK
        OK

; ---- A block that is written out where it stands. It has no arguments. ASKED: or a thing that is asked for its value
ASKED   = HERE
        LD   TK
        IFIS '[',INBLK
        SET  LIVE,0
        LDN  2
        DO   EXPR
        EMITS O_VALUE0
        SET  STM,1
        OK
INBLK   = HERE
        SAVE VP
        TOK
        SET  PBASE,0
        DO   PARAMS
        LD   CNT
        IFNOT 0,BADCNT
        DO   TEMPV
        DO   BODY
        DO   VALUED
        BACK VP
        GO   CLOSED
BADCNT  = HERE
        FAIL COUNT

; ============================================================
;  Messages that are written out as jumps
; ============================================================
; ---- INL is one of ifTrue: ifFalse: and: or: timesRepeat: to:do:, and TK is its block's [. What it is sent to is in V
INLINE  = HERE
        MOV  KP,KB
        BACK KB
        BACK X                  ; (RCV and SUP)
        BACK X
        SET  SUP,0
        LD   INL
        IFLESS S_AND,IFDO
        IFLESS S_AND+2,ANDOR
        IFIS S_AND+2,INLINE1
        FAR  TODO
INLINE1 = HERE
        FAR  TIMES

; ---- x ifTrue: [a] ifFalse: [b]      test, a, jump to the end, b
IFDO    = HERE
        SUBN S_IFTRUE
        ST   Q
        DO   TEST
        SAVE EL
        SAVE Q
        DO   INBLK
        BACK Q
        LD   TK                 ; is the other one there too?
        IFNOT T_KEY,IF9
        LD   KP
        DO   SELQ
        PLUS Q
        IFNOT S_IFFALSE,IF9
        SET  EL,0
        LD   STM
        IFIS 2,IF2              ; (after a ^ nobody needs that jump)
        SET  QF,0
        LDN  O_JMP
        DO   JUMP
IF2     = HERE
        BACK T
        NAT  FIX
        SAVE EL
        TOK
        DO   ASKED
IF9     = HERE
        NAT  ARRIVE
        BACK T
        NAT  FIX
JUMPED  = HERE
        SET  RCV,0
        FAR  EXCAS

; ---- a and: [b]      a, a jump if it is false, b. The jump waits: see TEST
ANDOR   = HERE
        SUBN S_AND
        ST   Q
        DO   TESTK
        SAVE EL
        SAVE Q
        DO   INBLK
        BACK T
        ADDN PF
        ST   Y                  ; Y = which row of jumps it joins: PF, or PT for or:
        BACK EL
        LD   EL
ANDOR1  = HERE                  ; what waits already goes to its end
        ST   X
        GET  CBUF
        IFNOT 0,ANDOR1
        LD   Y
        GET  $FE00
        PUT  CBUF
        MOV  X,Y
        LD   EL
        PUT  $FE00
        GO   JUMPED

; ---- n timesRepeat: [a]      i is a place in the frame without a name
TIMES   = HERE
        DO   HIDDEN
        SAVE INL
        SAVE OP
        SET  LIVE,0
        LD   INL
        DO   SLOTC
        EMITS O_PU0
        LDN  O_JNGT
        DO   JFALSE
        SAVE EL
        DO   INBLK
        BACK EL
        BACK QO
        BACK INL
        SET  LIVE,0
        LD   INL
        DO   SLOTC
        EMITS O_SUBB
        LDN  2
        BYTE1
        SET  LIVE,88
        LD   INL
        DO   SLOTC
LOOPEND = HERE
        LD   QO                 ; back to QO, and the jumps of EL come to here
        DO   LOOPED
        LD   EL
        NAT  FIX
        NAT  ARRIVE
        FAR  JUMPED
HIDDEN  = HERE                  ; INL = the next place in the frame, and V goes there
        MOV  INL,NSL
        INCR NSL
        SET  LIVE,88
        LD   INL
        FAR  SLOTC

; ---- a to: b do: [:i | c]      b waits in a place without a name
TODO    = HERE
        DO   HIDDEN
        EMITS O_POP
        SAVE INL
        SAVE VP
        MOV  QO,VP              ; i's entry will be the first of this block's
        TOK
        SET  PBASE,0
        DO   PARAMS
        LD   CNT
        IFIS 1,TODO1
        FAIL COUNT
TODO1   = HERE
        DO   TEMPV
        MOV  VE,QO
        SET  LIVE,88
        DO   VARC
        SAVE OP
        SET  LIVE,0
        DO   VARC
        SET  LIVE,44
        LD   INL
        DO   SLOTC
        LDN  O_JNLE
        DO   JFALSE
        SAVE EL
        DO   BODY
        DO   VALUED
        DO   CLOSED
        BACK EL
        BACK QO
        BACK VP
        MOV  VE,VP
        BACK X
        SET  LIVE,0
        DO   VARC
        EMITS O_ADDB
        LDN  2
        BYTE1
        SET  LIVE,88
        DO   VARC
        FAR  LOOPEND

; ---- [a] whileTrue: [b]      INL says which of the two it is
LOOP    = HERE
        LD   LIVE
        IFIS 0,LOOP1
        EMITS O_DUP             ; (a loop inside a sum: what V holds is still needed)
LOOP1   = HERE
        SAVE OP
        LD   INL
        SUBN S_WHILETRUE
        SAVE T
        DO   INBLK
        BACK Q
        DO   TEST
        SAVE EL
        TOK              ; (past whileTrue:)
        DO   ASKED
        BACK EL
        BACK QO
        FAR  LOOPEND
; ---- TK is a [. Does whileTrue: or whileFalse: stand behind its ]? T = INL = which, or 0. All is as it was afterwards
AHEAD   = HERE
        MOV  ML,SRC
        MOV  MH,SRC+1
        SET  INL,0
        SET  CNT,1              ; CNT = how many [ are open
AHEAD1  = HERE
        TOK
        IFIS '[',AHEAD3
        IFIS ']',AHEAD4
        IFIS T_STR,AHEAD2
        IFNOT 0,AHEAD1
        FAIL READ
AHEAD2  = HERE                  ; (a text may have a [ in it)
        NAT  STRCH
        IFIS 0,AHEAD1
        NAT  STEP
        GO   AHEAD2
AHEAD3  = HERE
        INCR CNT
        GO   AHEAD1
AHEAD4  = HERE
        DECR CNT
        IFNOT 0,AHEAD1
        SAVE ML
        SAVE MH
        TOK
        IFNOT T_KEY,AHEAD5
        LD   KP
        DO   SELQ
        SUBN S_WHILETRUE
        IFLESS 2,AHEAD6
AHEAD5  = HERE
        BACK SRC+1
        BACK SRC
        SET  TK,'['
        LD   INL
        OK
AHEAD6  = HERE
        ADDN S_WHILETRUE
        ST   INL
        GO   AHEAD5
        ENDS
