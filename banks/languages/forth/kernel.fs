\ ============================================================
\  Forth for VMH11: the words of the ROM that are written in Forth.
\
\  forth.asm has the basic words, in machine code. tools/forth_rows.py turns what is here into rows of bytes, as the ROM's own
\  compiler would, and says what it understands. docs/forth.md says what each word is for.
\
\  A name that starts with _ is the ROM's own, and cannot be typed. In ( ) is what a word finds on the stack, and after the
\  -- what it leaves there. The last one is on top.
\ ============================================================

\ ---- cells in page $FE, which forth.asm uses too
=BASE  $FE00 _+ CONSTANT BASE            \ what numbers are written in
=STATE $FE00 _+ CONSTANT STATE           \ not 0 while a word is being made
=INP   $FE00 _+ CONSTANT >IN             \ how far the text has been read
=BLKN  $FE00 _+ CONSTANT BLK             \ the block that is being read, or 0
=SRCA  $FE00 _+ CONSTANT _SRC            \ the text: where, and how long
=SRCID $FE00 _+ CONSTANT _ID
=LINE  $FE00 _+ CONSTANT _LINE
=FPOS  $FE00 _+ CONSTANT _FPOS
=DPL   $FE00 _+ CONSTANT _DP             \ HERE
=LXT   $FE00 _+ CONSTANT _LXT            \ the newest word's row
=NTH   $FE00 _+ CONSTANT _NTH            \ not 0: a word is being made and can't be found yet
=NT    $FE00 _+ CONSTANT _NT
=HLD   $FE00 _+ CONSTANT _HLD
=LWA   $FE00 _+ CONSTANT _LW             \ the last word that was read: where, and how long
=SDTAG $FE00 _+ CONSTANT _TAG            \ which sector of which file is in SDBUF
=MAGIC $FE00 _+ CONSTANT _MAGIC
=CUR   $FE00 _+ CONSTANT _CUR            \ the list that new words go to: one byte
=DOFF  $FE00 _+ CONSTANT _DOFF           \ where in SDBUF a file's entry in the directory is
=SLOT  $FE00 _+ CONSTANT _SLOT           \ and its number
=JOINL $FE00 _+ CONSTANT _JOIN
=TICK  $FE00 _+ CONSTANT _TICK
=STAMP $FE00 _+ CONSTANT _STAMP          \ which ROM this is

\ ---- places in RAM
=KVARS   CONSTANT _ORDER                \ the search order: how many lists, and their numbers, the first to look in first
$0400    CONSTANT _THREADS
$05FF    CONSTANT _NUMEND
$0540    CONSTANT _EWORD                \ a mistake: the word where it was,
$0600    CONSTANT _SDNAME
$0680    CONSTANT PAD
$0800    CONSTANT _FILES                \ 8 files of 32 bytes: see "Files"
$0900    CONSTANT _TIB                  \ the line that was typed
$0A00    CONSTANT _FIB                  \ the line of a file
$0B00    CONSTANT _SBUF                 \ two texts that S" read outside a word, 256 bytes each
$0F00    CONSTANT _ESC                  \ S\" builds its text here
$1000    CONSTANT _DICT
=ROWL    CONSTANT _ROWL                 \ where the ROM's rows are: see _ROW in forth.asm
=ROWH    CONSTANT _ROWH
$F1F0    CONSTANT _LIMIT                \ the dictionary may go up to here
$F1FC    CONSTANT _BUFS                 \ two blocks of 1,024 bytes, and 2 more each for a sector's checksum
$FA00    CONSTANT _SDBUF

\ SAVE keeps these two, and the search order before them
VARIABLE _WIDS                          \ the last number that a word list was given
VARIABLE _START                         \ the word that RESTORE starts, or 0
\ and not these
VARIABLE _FENCE                         \ the ROM's words end here
VARIABLE _LNT                           \ the newest word, for IMMEDIATE
VARIABLE _LV                            \ the jumps of LEAVE that wait for their LOOP
VARIABLE _DEP                           \ how deep the stack was at :
VARIABLE _KEY                           \ the last key that ACCEPT got
VARIABLE _WHICH                         \ which of S"'s two places is next
VARIABLE _MSG                           \ what ABORT" says: where, and how long
VARIABLE _MSG2
VARIABLE _EID                           \ a mistake: which file it was in, or 0,
VARIABLE _ELINE                         \   and the line
VARIABLE _DIRTY                         \ not 0: SDBUF has to be written to the card
VARIABLE _F                             \ the file that is being worked with
VARIABLE _N                             \ and how many bytes so far
VARIABLE _FTAG                          \ which line is in _FIB: where it starts in its file, and which file
VARIABLE _FTAG2
VARIABLE SCR                            \ the block that LIST showed last
VARIABLE _BF                            \ the file with the blocks, or 0
VARIABLE _BTAG                          \ which block is in each of the two buffers, + 1, and + $8000 if it was changed
VARIABLE _BTAG2
VARIABLE _BLAST                         \ which buffer was used last: 0 or 2
VARIABLE _HOW                           \ TRAVERSE-WORDLIST: the word to do. SAVE and RESTORE: _WRITE or _GET
VARIABLE _WHO                           \   the word list. And the file

\ ============================================================
\  Small words
\ ============================================================
SYNONYM CELL+ 2+
SYNONYM CELLS 2*
SYNONYM CHAR+ 1+
SYNONYM D>S DROP
SYNONYM FALSE 0

: CHARS ;
: ALIGN ;
: ALIGNED ;
: >BODY ( xt -- addr ) 3 + ;
: TUCK ( x1 x2 -- x2 x1 x2 ) SWAP OVER ;
: 2SWAP ( x1 x2 x3 x4 -- x3 x4 x1 x2 ) ROT >R ROT R> ;
: 2OVER ( x1 x2 x3 x4 -- x1 x2 x3 x4 x1 x2 ) >R >R 2DUP R> R> 2SWAP ;
: 2ROT ( d1 d2 d3 -- d2 d3 d1 ) 2>R 2SWAP 2R> 2SWAP ;
: 2R@ ( -- x1 x2 ) R> R> R@ OVER >R ROT >R SWAP ; COMPILE-ONLY
: ROLL ( xu ... x0 u -- xu-1 ... x0 xu ) DUP IF SWAP >R 1- RECURSE R> SWAP EXIT THEN DROP ;
: WITHIN ( n1 n2 n3 -- flag ) OVER - >R - R> U< ;
: _UMIN ( u1 u2 -- u3 ) 2DUP U< IF DROP EXIT THEN NIP ;
: HEX $10 BASE ! ;
: DECIMAL 10 BASE ! ;
: ERASE ( addr u -- ) 0 FILL ;
: BLANK ( addr u -- ) BL FILL ;
: MOVE ( from to u -- ) >R 2DUP U< IF R> CMOVE> EXIT THEN R> CMOVE ;
: _SGN ( n -- -1 | 0 | 1 ) DUP 0< SWAP 0> - ;
: COMPARE ( addr1 u1 addr2 u2 -- n )
  ROT 2DUP SWAP - >R MIN _COMP R> OVER IF DROP EXIT THEN NIP _SGN ;
: /STRING ( addr u n -- addr+n u-n ) TUCK - >R + R> ;
: -TRAILING ( addr u1 -- addr u2 ) BEGIN DUP WHILE 2DUP + 1- C@ BL = WHILE 1- REPEAT THEN ;
: SEARCH ( addr1 u1 addr2 u2 -- addr3 u3 flag )
  2>R 2DUP BEGIN DUP R@ U< 0= WHILE
    OVER 2R@ _COMP 0= IF 2SWAP 2DROP 2R> 2DROP TRUE EXIT THEN
    1 /STRING
  REPEAT 2DROP 2R> 2DROP 0 ;

\ ============================================================
\  Numbers of 32 bits, and what mixes both
\ ============================================================
: D- ( d1 d2 -- d3 ) DNEGATE D+ ;
: D0= ( d -- flag ) OR 0= ;
: D0< ( d -- flag ) NIP 0< ;
: D= ( d1 d2 -- flag ) D- OR 0= ;
: D< ( d1 d2 -- flag ) ROT 2DUP = IF 2DROP U< EXIT THEN > NIP NIP ;
: DU< ( ud1 ud2 -- flag ) ROT 2DUP = IF 2DROP U< EXIT THEN U> NIP NIP ;
: DABS ( d -- ud ) DUP 0< IF DNEGATE THEN ;
: D2* ( d1 -- d2 ) 2DUP D+ ;
: D2/ ( d1 -- d2 ) DUP 1 AND 15 LSHIFT >R 2/ SWAP 1 RSHIFT R> OR SWAP ;
: DMAX ( d1 d2 -- d3 ) 2OVER 2OVER D< IF 2SWAP THEN 2DROP ;
: DMIN ( d1 d2 -- d3 ) 2OVER 2OVER D< 0= IF 2SWAP THEN 2DROP ;
: M+ ( d1 n -- d2 ) S>D D+ ;
: M* ( n1 n2 -- d ) 2DUP XOR >R ABS SWAP ABS UM* R> 0< IF DNEGATE THEN ;
: SM/REM ( d n1 -- n2 n3 )
  2DUP XOR >R OVER >R ABS >R DABS R> UM/MOD
  SWAP R> 0< IF NEGATE THEN SWAP R> 0< IF NEGATE THEN ;
: FM/MOD ( d n1 -- n2 n3 )
  DUP >R SM/REM OVER IF OVER R@ XOR 0< IF 1- SWAP R@ + SWAP THEN THEN _RDROP ;
\ 48 bits in between: the low half times n1, and the high half times n1, 16 bits further up. Then as on paper
: M*/ ( d1 n1 n2 -- d2 )
  >R 2DUP XOR >R ABS >R DABS R> TUCK UM* 2SWAP UM*
  SWAP >R 0 D+ R> R> R> SWAP >R
  >R -ROT R@ UM/MOD -ROT R> UM/MOD
  SWAP >R SWAP R> R> 0< IF IF 1 M+ THEN DNEGATE EXIT THEN DROP ;

\ ============================================================
\  Printing
\ ============================================================
: SPACE BL EMIT ;
: SPACES ( n -- ) BEGIN DUP 0> WHILE SPACE 1- REPEAT DROP ;
: CR 13 EMIT 10 EMIT ;
: HOLD ( char -- ) TRUE _HLD +! _HLD @ C! ;
: HOLDS ( addr u -- ) BEGIN DUP WHILE 1- 2DUP + C@ HOLD REPEAT 2DROP ;
: <# _NUMEND _HLD ! ;
: # ( ud1 -- ud2 ) _UDBASE DUP 9 > IF 7 + THEN 48 + HOLD ;
: #S ( ud -- 0 0 ) BEGIN # 2DUP OR 0= UNTIL ;
: #> ( ud -- addr u ) 2DROP _HLD @ _NUMEND OVER - ;
: SIGN ( n -- ) 0< IF 45 HOLD THEN ;
: D.R ( d n -- ) >R TUCK DABS <# #S ROT SIGN #> R> OVER - SPACES TYPE ;
: D. ( d -- ) 0 D.R SPACE ;
: . ( n -- ) S>D D. ;
: U. ( u -- ) 0 D. ;
: .R ( n1 n2 -- ) >R S>D R> D.R ;
: U.R ( u n -- ) 0 SWAP D.R ;
: ? ( addr -- ) @ . ;
: _ESC[ 27 EMIT 91 EMIT ;
: PAGE _ESC[ ." 2J" _ESC[ ." H" ;
: _N. ( u -- ) BASE @ SWAP DECIMAL 0 <# #S #> TYPE BASE ! ;
: AT-XY ( x y -- ) _ESC[ 1+ _N. 59 EMIT 1+ _N. 72 EMIT ;

\ ============================================================
\  Mistakes. CATCH puts on the return stack where the text is read from (8 cells), and with _TRY the loop that runs, where to
\  go on, and how deep the data stack is. THROW goes back to all that
\ ============================================================
: _REFIB                                \ is the line that is being read still in _FIB? A file that was read in between has put
  BLK @ 0= _ID @ 0> AND IF              \   its own there
    _FPOS 2+ @ _FTAG @ XOR _ID @ _FTAG2 @ XOR OR IF
      _ID @ _F ! _FPOS 2@ _F @ 6 + 2! _FIB 255 _RDLINE DROP _SRC 2+ ! _FIB _SRC ! _TAGFIB
    THEN
  THEN ;
: CATCH ( i*x xt -- j*x 0 | i*x n ) _IN>R _TRY EXECUTE _UNTRY _REFIB ;
: _WHERE                                \ keep the word and the line, for the message
  _LW @ _EWORD 1+ _LW 2+ @ 31 _UMIN DUP _EWORD C! CMOVE
  BLK @ IF TRUE _EID ! BLK @ _ELINE ! EXIT THEN
  _ID @ 0 MAX _EID ! _LINE @ _ELINE ! ;
: THROW ( k*x n -- k*x | i*x n ) ?DUP IF _WHERE _THROW THEN ;
: ABORT TRUE THROW ;
: _ABORT" ( flag addr u -- ) ROT IF _MSG2 ! _MSG ! -2 THROW THEN 2DROP ;
\ What is wrong, in words: rows of a length, a number, and the text. The number is the THROW code turned round, less 128 if it
\ is above 255
: _TEXTS1 ERRORS" 3 Stack full|4 Stack empty|5 Return stack full|8 Dictionary full|9 Bad address|10 Division by zero|13 What is it|14 Only inside a word|15 In the ROM|16 A name is missing|22 Unfinished IF, DO or CASE|28 Stopped" ;
: _TEXTS2 ERRORS" 35 No such block|38 No such file|129 No card|130 Old card|131 Card failed|132 Not formatted|133 Card full|134 Too many files open|135 Another ROM made it|136 That file is there already" ;
: _FINDROW ( n addr u -- n addr2 u2 | n x 0 )     \ the text of the row that has number n
  BEGIN DUP WHILE
    OVER 1+ C@ 3 PICK = IF DROP COUNT SWAP 1+ SWAP EXIT THEN
    OVER C@ 2+ /STRING
  REPEAT ;
: _WHAT ( n -- )
  DUP NEGATE DUP 255 > IF 128 - THEN
  _TEXTS1 _FINDROW DUP 0= IF 2DROP _TEXTS2 _FINDROW DUP 0= IF ." Error " 3 PICK . THEN THEN TYPE 2DROP ;
: _REPORT ( n -- )
  DUP 0= IF DROP EXIT THEN
  CR DUP -2 = IF DROP _MSG @ _MSG2 @ TYPE ELSE DUP 1+ IF _WHAT ELSE DROP ." Aborted" THEN THEN
  ." : " _EWORD COUNT TYPE
  _EID @ ?DUP IF
    DUP 1+ IF ."  in " 12 + COUNT TYPE ."  line " ELSE DROP ."  in block " THEN _ELINE @ _N.
  THEN CR ;

\ ============================================================
\  Making words
\ ============================================================
: _ROOM ( u -- ) HERE + DUP HERE U< SWAP _LIMIT U> OR IF -8 THROW THEN ;
: ALLOT ( n -- ) DUP 0> IF DUP _ROOM THEN _DP +! ;
: UNUSED ( -- u ) _LIMIT HERE - ;
: _S, ( addr u -- ) HERE OVER ALLOT SWAP CMOVE ;
: LITERAL ( x -- )                      \ -1, 0, 1 and 2 are basic words. A number below 256 has one byte, any other two
  DUP 1+ 4 U< IF 1+ TOKENS" TRUE 0 1 2" DROP + C@ C, EXIT THEN
  HERE _JOIN !
  DUP 256 U< IF ['] _LIT8 C, C, EXIT THEN
  ['] _LIT C, , ; IMMEDIATE COMPILE-ONLY
: 2LITERAL ( x1 x2 -- ) SWAP POSTPONE LITERAL POSTPONE LITERAL ; IMMEDIATE COMPILE-ONLY
\ What a word is can be seen from the first byte of its row. A variable goes in as its address, and a constant as its number:
\ that is quicker than a call. And + right after a number is made one with it. _JOIN is where that number began. No jump may
\ come to the place between the two, so ] and BEGIN and THEN make it 0
: _JOINED ( -- flag )
  _JOIN @ DUP C@ ['] _LIT8 = IF ['] _+LIT8 2 ELSE ['] _+LIT 3 THEN ( where new long )
  2 PICK + HERE = IF SWAP C! TRUE EXIT THEN 2DROP 0 ;
: COMPILE, ( xt -- )
  DUP 256 U< IF
    DUP ['] + = IF _JOINED IF DROP EXIT THEN THEN C, EXIT
  THEN
  DUP C@
  DUP ['] _DOVAR = IF DROP 3 + POSTPONE LITERAL EXIT THEN
  DUP ['] _DOCON = IF DROP 1+ @ POSTPONE LITERAL EXIT THEN
  ['] _DOVAL = IF 1+ POSTPONE LITERAL ['] @ C, EXIT THEN
  ['] _CALL C, , ;
: [ 0 STATE ! ; IMMEDIATE
: ] TRUE STATE ! 0 _JOIN ! ;
: _NEW ( "name" -- ) PARSE-NAME DUP 0= IF -16 THROW THEN HERE _LNT ! _HEADER ;
: CREATE ( "name" -- ) _NEW ['] _DOVAR C, 0 , _REVEAL ;
: _DOES> R> _LXT @ ['] _DODOES OVER C! 1+ ! ;       \ the newest word goes on after DOES>. This one goes back to who called
: DOES> ['] _DOES> COMPILE, ; IMMEDIATE COMPILE-ONLY
: VARIABLE ( "name" -- ) CREATE 0 , ;
: 2VARIABLE ( "name" -- ) CREATE 0 , 0 , ;
: _NEW2 ( x token "name" -- ) _NEW C, , _REVEAL ;
: CONSTANT ( x "name" -- ) ['] _DOCON _NEW2 ;
: VALUE ( x "name" -- ) ['] _DOVAL _NEW2 ;
: DEFER ( "name" -- ) ['] ABORT ['] _DODEFER _NEW2 ;
: 2CONSTANT ( x1 x2 "name" -- ) CREATE , , DOES> 2@ ;
: 2VALUE ( x1 x2 "name" -- ) 2CONSTANT ;
: BUFFER: ( u "name" -- ) CREATE ALLOT ;
: : ( "name" -- ) _NEW DEPTH _DEP ! ] ;
: :NONAME ( -- xt ) HERE DUP _LXT ! 0 _NTH C! DEPTH _DEP ! ] ;
: _DONE DEPTH _DEP @ - IF -22 THROW THEN ;
: ; _DONE ['] EXIT C, 0 STATE ! _REVEAL ; IMMEDIATE COMPILE-ONLY
: IMMEDIATE _LNT @ DUP C@ 128 OR SWAP C! ;
: RECURSE ['] _CALL C, _LXT @ , ; IMMEDIATE COMPILE-ONLY

: _FIND ( "name" -- xt flags ) PARSE-NAME FIND-NAME DUP 0= IF -13 THROW THEN _NT>XT ;
: ' ( "name" -- xt ) _FIND DROP ;
: ['] ' POSTPONE LITERAL ; IMMEDIATE COMPILE-ONLY
: [COMPILE] ' COMPILE, ; IMMEDIATE COMPILE-ONLY
: POSTPONE ( "name" -- )
  _FIND 128 AND IF COMPILE, EXIT THEN
  POSTPONE LITERAL ['] COMPILE, COMPILE, ; IMMEDIATE COMPILE-ONLY
: CHAR ( "name" -- char ) PARSE-NAME DROP C@ ;
: [CHAR] CHAR POSTPONE LITERAL ; IMMEDIATE COMPILE-ONLY
: _IMM? ( flags -- 1 | -1 ) 128 AND IF 1 EXIT THEN TRUE ;
: FIND ( addr -- addr 0 | xt 1 | xt -1 ) DUP COUNT FIND-NAME DUP IF NIP _NT>XT _IMM? THEN ;
: SEARCH-WORDLIST ( addr u wid -- 0 | xt 1 | xt -1 ) _LOOKUP DUP IF _NT>XT _IMM? THEN ;
\ What does this Forth have room for? The answers are the constants of word list 2, which is empty: ENVIRON.FTH on the card
\ fills it. An unknown question is answered with 0, as the standard says
: ENVIRONMENT? ( addr u -- 0 | i*x -1 ) 2 SEARCH-WORDLIST IF EXECUTE TRUE EXIT THEN 0 ;

\ TO, IS and ACTION-OF all work with the cell that comes after a word's first byte. (A 2VALUE's two cells come after three)
: _BODY1 ( "name" -- addr ) ' 1+ STATE @ IF POSTPONE LITERAL THEN ;
: TO ( x "name" -- )
  ' DUP C@ ['] _DODOES = IF
    3 + STATE @ IF POSTPONE LITERAL POSTPONE 2! ELSE 2! THEN EXIT
  THEN 1+ STATE @ IF POSTPONE LITERAL POSTPONE ! ELSE ! THEN ; IMMEDIATE
: IS _BODY1 STATE @ IF POSTPONE ! ELSE ! THEN ; IMMEDIATE
: ACTION-OF _BODY1 STATE @ IF POSTPONE @ ELSE @ THEN ; IMMEDIATE
: DEFER@ ( xt1 -- xt2 ) 1+ @ ;
: DEFER! ( xt2 xt1 -- ) 1+ ! ;

\ ---- jumps. An "orig" is a jump ahead that waits for its place: the address of its two bytes. A "dest" is a place to
\      jump back to
: _MARK ( token -- orig ) C, HERE 0 , ;
: AHEAD ( -- orig ) ['] _BRANCH _MARK ; IMMEDIATE COMPILE-ONLY
: IF ( -- orig ) ['] _0BRANCH _MARK ; IMMEDIATE COMPILE-ONLY
: THEN ( orig -- )                      \ less than 256 bytes: how far. If not, the address, and the jump is the long one
  0 _JOIN ! DUP 1- C@ ( orig token )
  DUP ['] _BRANCH = OVER ['] _0BRANCH = OR IF
    HERE 2 PICK - 1+ ( orig token far )
    DUP 256 U< IF NIP SWAP C! EXIT THEN DROP
    ['] _BRANCH = IF ['] _JUMP ELSE ['] _0JUMP THEN OVER 1- C!
  ELSE DROP THEN
  HERE SWAP ! ; IMMEDIATE COMPILE-ONLY
: _TOBACK ( dest near far -- )
  2 PICK HERE - ( dest near far by )
  DUP -257 U> IF NIP SWAP C, C, DROP EXIT THEN
  DROP NIP C, , ;
: BEGIN ( -- dest ) 0 _JOIN ! HERE ; IMMEDIATE COMPILE-ONLY
: AGAIN ( dest -- ) ['] _BACK ['] _JUMP _TOBACK ; IMMEDIATE COMPILE-ONLY
: UNTIL ( dest -- ) ['] _0BACK ['] _0JUMP _TOBACK ; IMMEDIATE COMPILE-ONLY
: ELSE ( orig1 -- orig2 ) POSTPONE AHEAD SWAP POSTPONE THEN ; IMMEDIATE COMPILE-ONLY
: WHILE ( dest -- orig dest ) POSTPONE IF SWAP ; IMMEDIATE COMPILE-ONLY
: REPEAT ( orig dest -- ) POSTPONE AGAIN POSTPONE THEN ; IMMEDIATE COMPILE-ONLY
\ The jumps out of a loop hang in a chain: each one's two bytes have the address of the one before
: _LVMARK HERE _LV @ , _LV ! ;
: DO _LV @ 0 _LV ! ['] _DO C, HERE ; IMMEDIATE COMPILE-ONLY
: ?DO _LV @ 0 _LV ! ['] _?DO C, _LVMARK HERE ; IMMEDIATE COMPILE-ONLY
: LEAVE ['] UNLOOP C, ['] _JUMP C, _LVMARK ; IMMEDIATE COMPILE-ONLY
: _LOOPEND ( chain -- ) _LV @ BEGIN ?DUP WHILE DUP @ HERE ROT ! REPEAT _LV ! ;
: LOOP ['] _LOOP ['] _LOOPJ _TOBACK _LOOPEND ; IMMEDIATE COMPILE-ONLY
: +LOOP ['] _+LOOP C, , _LOOPEND ; IMMEDIATE COMPILE-ONLY
: CASE ( -- 0 ) 0 ; IMMEDIATE COMPILE-ONLY
: OF ( -- orig ) ['] _OF _MARK ; IMMEDIATE COMPILE-ONLY
: ENDOF ( orig1 -- orig2 ) POSTPONE ELSE ; IMMEDIATE COMPILE-ONLY
: ENDCASE ( 0 orig ... -- ) POSTPONE DROP BEGIN ?DUP WHILE POSTPONE THEN REPEAT ; IMMEDIATE COMPILE-ONLY
: CS-PICK ( n -- ) PICK ; COMPILE-ONLY
: CS-ROLL ( n -- ) ROLL ; COMPILE-ONLY

\ ---- [IF]: words are read and dropped up to the [ELSE] or [THEN] that belongs to it, on later lines too
: [THEN] ; IMMEDIATE
: _XT ( addr u -- xt | 0 ) FIND-NAME DUP IF _NT>XT DROP THEN ;
: [ELSE]
  1 BEGIN ( how deep )
    BEGIN PARSE-NAME DUP WHILE
      _XT DUP ['] [IF] = IF DROP 1+ ELSE
        DUP ['] [THEN] = IF DROP 1- ELSE
          ['] [ELSE] = IF 1- DUP IF 1+ THEN THEN
      THEN THEN
      ?DUP 0= IF EXIT THEN
    REPEAT 2DROP
  REFILL 0= UNTIL DROP ; IMMEDIATE
: [IF] ( flag -- ) 0= IF POSTPONE [ELSE] THEN ; IMMEDIATE
: [DEFINED] ( "name" -- flag ) PARSE-NAME FIND-NAME 0<> ; IMMEDIATE
: [UNDEFINED] ( "name" -- flag ) PARSE-NAME FIND-NAME 0= ; IMMEDIATE

\ ---- texts
: SLITERAL ( addr u -- ) ['] _SLIT C, DUP C, _S, ; IMMEDIATE COMPILE-ONLY
: _KEEP ( addr1 u -- addr2 u )          \ outside a word: the text goes to one of two places, turn about
  _WHICH @ 256 XOR DUP _WHICH ! _SBUF + SWAP 255 _UMIN 2DUP 2>R CMOVE 2R> ;
: _TEXT ( addr u -- ) STATE @ IF POSTPONE SLITERAL EXIT THEN _KEEP ;
: _"  ( "ccc<quote>" -- addr u ) 34 PARSE ;
: S" _" _TEXT ; IMMEDIATE
: ." _" STATE @ IF POSTPONE SLITERAL POSTPONE TYPE ELSE TYPE THEN ; IMMEDIATE
\ S\" has things in it that start with \ and stand for one character: \n, \q, \x41 ...
: _C ( -- char ) SOURCE >IN @ /STRING IF C@ 1 >IN +! ELSE DROP 34 THEN ;
: _HEX2 ( -- char )
  BASE @ HEX 0 0 SOURCE DROP >IN @ + 2 >NUMBER 2DROP DROP SWAP BASE ! 2 >IN +! ;
: S\"
  _ESC DUP BEGIN ( start to )
    _C DUP 34 - WHILE
    DUP 92 = IF
      DROP _C DUP 120 = IF DROP _HEX2 ELSE
        DUP 109 = IF DROP 13 OVER C! 1+ 110 THEN    \ \m is two: CR and LF
        S" abeflnqrtvz" 2 PICK _SCAN                \ which of these is it? Then the same one of those
        DUP 11 < IF NIP BYTES" 7 8 27 12 10 10 34 13 9 11 0" DROP + C@ ELSE DROP THEN
    THEN THEN
    OVER C! 1+
  REPEAT DROP OVER - _TEXT ; IMMEDIATE
: C" _" POSTPONE SLITERAL POSTPONE DROP POSTPONE 1- ; IMMEDIATE COMPILE-ONLY
: ABORT" _" _TEXT ['] _ABORT" STATE @ IF COMPILE, ELSE EXECUTE THEN ; IMMEDIATE
: .( 41 PARSE TYPE ; IMMEDIATE

\ ============================================================
\  The search order: _ORDER has how many lists there are, and a byte for each
\ ============================================================
: FORTH-WORDLIST ( -- wid ) 1 ;
: WORDLIST ( -- wid ) 1 _WIDS +! _WIDS @ ;
: GET-CURRENT ( -- wid ) _CUR C@ ;
: SET-CURRENT ( wid -- ) _CUR C! ;
: GET-ORDER ( -- widn ... wid1 n ) _ORDER C@ BEGIN DUP WHILE DUP _ORDER + C@ SWAP 1- REPEAT DROP _ORDER C@ ;
: SET-ORDER ( widn ... wid1 n -- )
  DUP 0< IF DROP 1 1 THEN DUP 16 U> IF -49 THROW THEN
  DUP _ORDER C! 0 ?DO _ORDER 1+ I + C! LOOP ;
: ALSO GET-ORDER OVER SWAP 1+ SET-ORDER ;
: PREVIOUS GET-ORDER NIP 1- SET-ORDER ;
: ONLY TRUE SET-ORDER ;
: _FIRST ( wid -- ) >R GET-ORDER NIP R> SWAP SET-ORDER ;
: FORTH 1 _FIRST ;
: DEFINITIONS _ORDER 1+ C@ SET-CURRENT ;
: ORDER GET-ORDER BEGIN DUP WHILE SWAP . 1- REPEAT DROP ." - " GET-CURRENT . ;

\ ---- "nt", a name token, is where a word starts in the dictionary
: NAME>STRING ( nt -- addr u ) DUP 4 + SWAP C@ 31 AND ;
: NAME>INTERPRET ( nt -- xt | 0 ) _NT>XT 64 AND IF DROP 0 THEN ;
: NAME>COMPILE ( nt -- xt1 xt2 ) _NT>XT 128 AND IF ['] EXECUTE EXIT THEN ['] COMPILE, ;
: TRAVERSE-WORDLIST ( i*x xt wid -- j*x ) \ xt is ( nt -- flag ), and 0 ends it
  _WHO ! _HOW ! _THREADS 256 OVER + SWAP DO
    I @ BEGIN ?DUP WHILE
      DUP 1+ C@ _WHO @ = IF DUP >R _HOW @ EXECUTE R> SWAP 0= IF DROP UNLOOP EXIT THEN THEN 2+ @
    REPEAT
  2 +LOOP ;
: _.NAME ( flag nt -- flag 1 ) 2DUP _FENCE @ U< = IF NAME>STRING TYPE SPACE ELSE DROP THEN 1 ;
: _.LIST ( flag -- ) ['] _.NAME _ORDER 1+ C@ TRAVERSE-WORDLIST DROP CR ;
: WORDS CR TRUE _.LIST 0 _.LIST ;       \ the ROM's, and then on a new line your own
\ ---- forget the words from an address on
: _TRIM ( addr -- )
  _THREADS 256 OVER + SWAP DO
    I @ BEGIN 2DUP U> 0= WHILE 2+ @ REPEAT I !
  2 +LOOP _DP ! ;
: FORGET ( "name" -- )
  PARSE-NAME FIND-NAME DUP 0= IF -13 THROW THEN DUP _FENCE @ U< IF -15 THROW THEN _TRIM ;
: MARKER ( "name" -- )
  HERE CREATE , _CUR C@ C, _ORDER 20 _S,
  DOES> DUP 3 + _ORDER 20 CMOVE DUP 2+ C@ _CUR C! @ _TRIM ;
: N>R ( i*n n -- ) DUP BEGIN DUP WHILE ROT R> SWAP >R >R 1- REPEAT DROP R> SWAP >R >R ; COMPILE-ONLY
: NR> ( -- i*n n ) R> R> SWAP >R DUP BEGIN DUP WHILE R> R> SWAP >R -ROT 1- REPEAT DROP ; COMPILE-ONLY
: SYNONYM ( "new" "old" -- )
  _NEW _FIND 192 AND 32 OR _LNT @ C@ OR _LNT @ C! , _REVEAL ;
: BEGIN-STRUCTURE ( "name" -- addr 0 ) CREATE HERE 0 0 , DOES> @ ;
: END-STRUCTURE ( addr n -- ) SWAP ! ;
: +FIELD ( n1 n2 "name" -- n3 ) CREATE OVER , + DOES> @ + ;
: FIELD: 2 +FIELD ;
: CFIELD: 1 +FIELD ;
: CODE TRUE ABORT" Machine code cannot run from RAM here, so there are no CODE words" ;
: ;CODE CODE ; IMMEDIATE
: BYE QUIT ;

\ ============================================================
\  Reading the text
\ ============================================================
: SOURCE ( -- addr u ) _SRC @ _SRC 2+ @ ;
: SOURCE-ID ( -- n ) _ID @ ;
: _SOURCE! ( addr u -- ) _SRC 2+ ! _SRC ! 0 >IN ! ;
: EKEY? KEY? ;
: EMIT? TRUE ;
: TICKS ( -- u ) _TICK @ ;              \ a number that nobody can foresee, once a key has been pressed
: _SOON ( -- flag )                     \ does another key come in the next 50 milliseconds?
  50 BEGIN KEY? 0= WHILE 1- DUP WHILE 1 MS REPEAT THEN 0= 0= ;
: EKEY ( -- x )                         \ an arrow is three keys, Esc [ and a letter. It is 256 + the letter here
  KEY DUP 27 = IF _SOON IF
    DROP KEY DROP KEY DUP 65 U< IF KEY DROP THEN 256 +
  THEN THEN ;
: EKEY>CHAR ( x -- x 0 | char -1 ) DUP 256 U< ;
: EKEY>FKEY ( x -- x flag ) DUP 255 U> ;
321 CONSTANT K-UP
322 CONSTANT K-DOWN
323 CONSTANT K-RIGHT
324 CONSTANT K-LEFT
: ACCEPT ( addr n1 -- n2 )
  >R 0 BEGIN ( addr n2 )
    EKEY _KEY @ OVER _KEY !
    13 = OVER 10 = AND IF DROP ELSE     \ (a line feed after an Enter belongs to it)
    DUP 13 = OVER 10 = OR IF DROP NIP _RDROP EXIT THEN
    DUP 8 = OVER 127 = OR IF
      DROP DUP IF 1- 8 EMIT SPACE 8 EMIT THEN
    ELSE
      DUP 9 = IF DROP BL THEN
      DUP BL 255 WITHIN 2 PICK R@ U< AND IF DUP EMIT >R 2DUP + R> SWAP C! 1+ ELSE DROP THEN
    THEN THEN
  AGAIN ;
: _TAGFIB _FPOS 2+ @ _FTAG ! _ID @ _FTAG2 ! ;
: REFILL ( -- flag )
  BLK @ IF 1 BLK +! BLK @ BLOCK 1024 _SOURCE! TRUE EXIT THEN
  _ID @ 0< IF 0 EXIT THEN
  _ID @ 0= IF _TIB DUP 255 ACCEPT _SOURCE! TRUE EXIT THEN
  _ID @ _F ! _F @ 6 + 2@ _FPOS 2!
  _FIB 255 _RDLINE DUP IF 1 _LINE +! _TAGFIB SWAP _FIB SWAP _SOURCE! EXIT THEN NIP ;
: SAVE-INPUT ( -- x1 x2 x3 x4 x5 x6 6 ) >IN @ _FPOS 2@ _LINE @ BLK @ SOURCE-ID 6 ;
: RESTORE-INPUT ( x1 ... x6 6 -- flag )
  DROP SOURCE-ID <> IF 2DROP 2DROP DROP TRUE EXIT THEN
  DUP BLK @ <> IF DUP BLOCK 1024 _SOURCE! THEN BLK !
  _LINE ! _FPOS 2! >IN ! _REFIB 0 ;
: ( BEGIN
    41 PARSE + SOURCE + = IF SOURCE-ID 0> IF REFILL ELSE 0 THEN ELSE 0 THEN
  0= UNTIL ; IMMEDIATE
: \ BLK @ IF >IN @ 63 + -64 AND >IN ! EXIT THEN
  BEGIN SOURCE NIP DUP >IN !            \ a file's line that fills all 255 characters goes on in the next ones: they are remark too
    255 = SOURCE-ID 0> AND WHILE REFILL WHILE -1 _LINE +!
  REPEAT THEN ; IMMEDIATE
: WORD ( char "<chars>ccc<char>" -- addr )
  >R SOURCE >IN @ /STRING BEGIN DUP WHILE
    OVER C@ R@ BL = IF BL 1+ U< ELSE R@ = THEN WHILE 1 /STRING
  REPEAT THEN NIP SOURCE NIP SWAP - >IN ! R> PARSE
  255 _UMIN DUP HERE C! HERE 1+ SWAP 2DUP + BL SWAP C! CMOVE HERE ;

\ 'A' is a letter's number. # $ and % in front are for 10, 16 and 2, and a point at the end makes 32 bits
: _NUMBER? ( addr u -- 0 | n 1 | d 2 )
  OVER C@ 39 = IF                       \ 'A', and 'A as gforth has it too
    DUP 2 = OVER 3 = 3 PICK 2+ C@ 39 = AND OR IF DROP 1+ C@ 1 EXIT THEN
  THEN
  BASE @ >R
  OVER C@ 35 - DUP 3 U< IF
    ?DUP IF 1- IF 2 ELSE 16 THEN ELSE 10 THEN BASE ! 1 /STRING
  ELSE DROP THEN
  OVER C@ 45 = DUP >R IF 1 /STRING THEN
  DUP IF 0 0 2SWAP >NUMBER ELSE 0 0 2SWAP DROP 2 THEN ( ud addr u )
  R> R> BASE ! >R ( ud addr u ; R: sign )
  DUP 1 U> IF 2DROP 2DROP _RDROP 0 EXIT THEN
  IF C@ 46 - IF 2DROP _RDROP 0 EXIT THEN R> IF DNEGATE THEN 2 EXIT THEN
  2DROP R> IF NEGATE THEN 1 ;
: INTERPRET
  BEGIN BLK @ IF BLK @ BLOCK _SRC ! THEN  \ (what the last word did may have put the block somewhere else)
    PARSE-NAME DUP WHILE
    2DUP FIND-NAME ?DUP IF
      NIP NIP _NT>XT ( xt flags )
      STATE @ IF 128 AND IF EXECUTE ELSE COMPILE, THEN
      ELSE 64 AND IF -14 THROW THEN EXECUTE THEN
    ELSE
      _NUMBER? DUP 0= IF -13 THROW THEN
      STATE @ IF 1- IF POSTPONE 2LITERAL ELSE POSTPONE LITERAL THEN ELSE DROP THEN
    THEN
    DEPTH 0< IF -4 THROW THEN
  REPEAT 2DROP 0 _ROOM ;
: EVALUATE ( i*x addr u -- j*x )
  _IN>R _SOURCE! TRUE _ID ! 0 BLK ! INTERPRET _R>IN _REFIB ;
: _AUTO S" START.FTH" INCLUDED ;         \ at power-on, if there is a card with such a file
: _LINES
  BEGIN 0 _ID ! 0 BLK ! REFILL DROP SPACE INTERPRET
    $A55A _MAGIC !
    STATE @ IF ."  compiled" ELSE ."  ok" THEN CR
  AGAIN ;
: _UNDO                                 \ a word that was not finished goes away again
  _NTH C@ IF _NT @ _DP ! 0 _NTH C! THEN 0 STATE ! 0 _ID ! 0 BLK ! ;
: QUIT
  _RSP0 _UNDO
  BEGIN ['] _LINES CATCH _REPORT 0 _DSP! _UNDO $A55A _MAGIC ! AGAIN ;
: _NOFILE 0 _SDNAME 12 + C! TRUE _TAG ! 0 _DIRTY ! 0 _BF ! _BTAG 4 ERASE _FILES 256 ERASE ;
: _HELLO ." VMH11 Forth  " UNUSED U. ." bytes free" CR ;
: _HI ." Reset" CR ;
\ _HELP shows how all this works, if the card has the page and Esc is the first key. It uses SDBUF, so _NOFILE comes behind it. With a
\ START.FTH it does not come: whoever wrote that one knows, and a program that starts by itself must not wait for a key
: _COLD
  HERE _FENCE ! 3 _WIDS ! ONLY DECIMAL _NOFILE _RSP0 0 _DSP! _UNDO _HELLO
  ['] _AUTO CATCH DUP -38 = OVER -256 < OR
  IF DROP _HELP IF _HELLO THEN _NOFILE ELSE _REPORT THEN QUIT ;                 \ (no file or no card: nothing is wrong)
: _WARM _HI _HELP IF _HI THEN _NOFILE QUIT ;

\ ============================================================
\  Files. A file that is open has 32 bytes in _FILES, and their address is its number:
\       0  its number on the card, or 0 if these 32 bytes are free     1  not 0: it was written to
\       2  its length, 2 cells                                         6  where the next byte is, 2 cells
\      12  its name, a length and up to 12 characters
\  SDBUF holds one sector. Everything goes through it
\ ============================================================
: _IOR ( ior -- ) DUP IF _WHERE _THROW THEN DROP ;
: _FLUSHB _DIRTY @ IF 0 _DIRTY ! _SDBUF _TAG 2@ SWAP 7 _SECTOR _IOR THEN ;
: _DIRUSE _FLUSHB TRUE _TAG ! ;         \ SDBUF is wanted for the directory
: _GETSEC ( slot sector -- )
  2DUP _TAG 2@ D= IF 2DROP EXIT THEN
  _FLUSHB TRUE _TAG ! 2DUP SWAP _SDBUF -ROT 0 _SECTOR _IOR _TAG 2! ;
: _AT ( -- addr u )                     \ where the next byte of _F is in SDBUF, and how many there are up to the end of that
  _F @ C@ _F @ 6 + 2@ ( slot lo hi )
  7 LSHIFT OVER 9 RSHIFT OR ROT SWAP _GETSEC
  511 AND 512 OVER - SWAP _SDBUF + SWAP ;
: _LEFT ( -- u )                        \ how many bytes are left to read, 65,535 at the most
  _F @ 2+ 2@ _F @ 6 + 2@ D- IF DROP TRUE THEN ;
: _ADV ( u -- ) _F @ 6 + DUP >R 2@ ROT 0 D+ R> 2! ;
: _READ ( addr u fid -- u2 )
  _F ! 0 _N !
  BEGIN _LEFT _UMIN DUP WHILE
    _AT 2 PICK _UMIN ( addr u from n )
    >R 2 PICK R@ CMOVE R@ _ADV R@ _N +! R> /STRING
  REPEAT 2DROP _N @ ;
: _GROW                                 \ the file is as long as the place where the next byte goes, at least
  _F @ 6 + 2@ _F @ 2+ 2@ DU< 0= IF _F @ 6 + 2@ _F @ 2+ 2! THEN TRUE _F @ 1+ C! ;
: _WRITE ( addr u fid -- )
  _F ! BEGIN DUP WHILE
    _F @ 6 + @ 1 U> IF -261 THROW THEN  \ (128K is the most)
    _AT 2 PICK _UMIN ( addr u to n )
    >R 2 PICK SWAP R@ CMOVE TRUE _DIRTY ! R@ _ADV _GROW R> /STRING
  REPEAT 2DROP ;
: _RDLINE ( addr u -- u2 flag )         \ a line of _F, without its end
  0 _N ! OVER >R
  _LEFT 0= IF 2DROP _RDROP 0 0 EXIT THEN
  BEGIN _LEFT _UMIN DUP WHILE
    _AT 2 PICK _UMIN ( addr u from n )
    2DUP 10 _SCAN ( addr u from n k )
    TUCK > >R >R ( addr u from ; R: found k )
    2 PICK R@ CMOVE R@ _ADV R@ _N +! R> /STRING R>
    IF 1 _ADV DROP 0 THEN
  REPEAT 2DROP
  _N @ DUP IF R@ OVER + 1- C@ 13 = + THEN _RDROP TRUE ;
\ ---- the directory
: _NAME ( addr u -- )                   \ a name for the card: 12 characters at the most, and a 0
  12 _UMIN _SDNAME SWAP 2DUP + 0 SWAP C! CMOVE ;
: _UPPER _SDNAME BEGIN DUP C@ ?DUP WHILE DUP 97 123 WITHIN IF 32 - OVER C! ELSE DROP THEN 1+ REPEAT DROP ;
: _SEEK ( n -- flag ) _SDFIND _IOR ;
: _HAVE ( addr u -- flag )              \ is there such a file? As it was typed, or else in capitals
  _DIRUSE _NAME 0 _SEEK DUP IF DROP _UPPER 0 _SEEK THEN 0= ;
: _ENTRY ( -- addr ) _DOFF C@ _SDBUF + ;
: _SLOTF ( -- fid )                     \ 32 bytes that are free
  _FILES 8 0 DO DUP C@ 0= IF UNLOOP EXIT THEN 32 + LOOP -262 THROW ;
: _OPENED ( -- fid )
  _SLOTF >R _SLOT C@ R@ ! _ENTRY 13 + DUP @ SWAP 2+ C@ R@ 2+ 2! 0 0 R@ 6 + 2!
  _SDNAME 12 0 _SCAN DUP R@ 12 + C! _SDNAME SWAP R@ 13 + SWAP CMOVE R> ;
: _OPEN ( addr u -- fid ) _HAVE 0= IF -38 THROW THEN _OPENED ;
: _LENGTH! ( ud -- ) _ENTRY 15 + C! _ENTRY 13 + ! _SDDIRW _IOR ;
: _MAKE ( addr u -- fid )
  _HAVE 0= IF
    12 _SEEK IF -261 THROW THEN _ENTRY 12 ERASE _SDNAME DUP 12 0 _SCAN _ENTRY SWAP CMOVE
  THEN 0 0 _LENGTH! _OPENED TRUE OVER 1+ C! ;
: _CLOSE ( fid -- )
  DUP _F ! 1+ C@ IF
    _F @ 2+ 2@ 2DUP _F @ 6 + 2! NIP 2 < IF 0 _AT DROP C! TRUE _DIRTY ! THEN     \ a 0 comes after a file's last byte
    _DIRUSE _F @ 12 + COUNT _NAME 0 _SEEK 0= IF _F @ 2+ 2@ _LENGTH! THEN
    0 _F @ 1+ C!
  THEN ;
: _DEL ( addr u -- ) _HAVE 0= IF -38 THROW THEN 0 _ENTRY C! _SDDIRW _IOR ;
\ ---- What Forth 2012 calls them. Each gives an "ior": 0, or what is wrong
0 CONSTANT R/O
1 CONSTANT W/O
2 CONSTANT R/W
: BIN ;
: OPEN-FILE ( addr u fam -- fid ior ) DROP ['] _OPEN CATCH DUP IF NIP THEN ;
: CREATE-FILE ( addr u fam -- fid ior ) DROP ['] _MAKE CATCH DUP IF NIP THEN ;
: CLOSE-FILE ( fid -- ior ) DUP >R ['] _CLOSE CATCH DUP IF NIP THEN 0 R> C! ;
: FLUSH-FILE ( fid -- ior ) ['] _CLOSE CATCH DUP IF NIP THEN ;
: DELETE-FILE ( addr u -- ior ) ['] _DEL CATCH DUP IF NIP NIP THEN ;
: READ-FILE ( addr u1 fid -- u2 ior ) ['] _READ CATCH DUP IF NIP NIP THEN ;
: WRITE-FILE ( addr u fid -- ior ) ['] _WRITE CATCH DUP IF >R 2DROP DROP R> THEN ;
: READ-LINE ( addr u1 fid -- u2 flag ior ) _F ! ['] _RDLINE CATCH ;
: WRITE-LINE ( addr u fid -- ior )
  DUP >R WRITE-FILE ?DUP IF _RDROP EXIT THEN $0A0D PAD ! PAD 2 R> WRITE-FILE ;
: FILE-POSITION ( fid -- ud ior ) 6 + 2@ 0 ;
: FILE-SIZE ( fid -- ud ior ) 2+ 2@ 0 ;
: REPOSITION-FILE ( ud fid -- ior ) 6 + 2! 0 ;
: RESIZE-FILE ( ud fid -- ior ) TRUE OVER 1+ C! 2+ 2! 0 ;
: _REN ( addr1 u1 addr2 u2 -- )
  _HAVE IF -264 THROW THEN _SDNAME PAD 13 CMOVE _HAVE 0= IF -38 THROW THEN PAD _ENTRY 12 CMOVE _SDDIRW _IOR ;
: RENAME-FILE ( addr1 u1 addr2 u2 -- ior ) ['] _REN CATCH DUP IF >R 2DROP 2DROP R> THEN ;
: FILE-STATUS ( addr u -- x ior ) _HAVE IF 0 0 EXIT THEN 0 -38 ;
: DIR CR _DIRUSE _SDFIRST _IOR 0 BEGIN ( how many so far )      \ three on a line, each with its length
    _ENTRY C@ IF                                               \ (a free entry starts with a 0)
      _ENTRY DUP 13 0 _SCAN TUCK TYPE 13 SWAP - SPACES _ENTRY 13 + DUP @ SWAP 2+ C@ 7 D.R
      1+ DUP 3 MOD IF 5 SPACES ELSE CR THEN
    THEN _SDNEXT 0= UNTIL 3 MOD IF CR THEN ;
: _INCL BEGIN REFILL WHILE INTERPRET REPEAT ;
: INCLUDE-FILE ( i*x fid -- j*x )
  _IN>R _ID ! 0 BLK ! 0 _LINE ! ['] _INCL CATCH _ID @ CLOSE-FILE DROP _R>IN _REFIB ?DUP IF _THROW THEN ;
\ INCLUDED puts the file's name into word list 3, unless a word is being made. REQUIRED looks there
: _SEEN ( addr u -- )
  2DUP 3 _LOOKUP _NTH C@ OR IF 2DROP EXIT THEN
  _CUR C@ 3 _CUR C! -ROT _HEADER 0 C, _REVEAL _CUR C! ;
: INCLUDED ( i*x addr u -- j*x ) 0 OPEN-FILE _IOR DUP 12 + >R INCLUDE-FILE R> COUNT _SEEN ;
: REQUIRED ( i*x addr u -- i*x | j*x ) 2DUP 3 _LOOKUP IF 2DROP EXIT THEN INCLUDED ;
: REQUIRE ( "name" -- ) PARSE-NAME REQUIRED ;
: INCLUDE ( i*x "name" -- j*x ) PARSE-NAME INCLUDED ;

\ ============================================================
\  Blocks: 1,024 bytes each, number 0 to 127, one after the other in a file. USE says which file. Two are in RAM at a time
\ ============================================================
: _BUF ( k -- addr ) 513 * _BUFS + ;    \ k: 0 or 2, one buffer or the other
: _2SEC ( addr u rw -- )                \ both sectors of a block
  _HOW ! 2* 2 0 DO 2DUP I + SWAP I 9 LSHIFT + SWAP _BF @ C@ _HOW @ _SECTOR _IOR LOOP 2DROP ;
: _BLOCKS ( -- u ) _BF @ 2+ 2@ 1023 0 D+ 6 LSHIFT SWAP 10 RSHIFT OR ;       \ how many the file has
: _PUTB ( addr u -- )                   \ write a block. If the file ends before it, all blanks go up to there first
  _BLOCKS BEGIN 2DUP > WHILE
    _DIRUSE _SDBUF 512 BLANK 2 0 DO _SDBUF OVER 2* I + _BF @ C@ 7 _SECTOR _IOR LOOP 1+
  REPEAT DROP
  DUP 1+ _BLOCKS MAX DUP 10 LSHIFT SWAP 6 RSHIFT _BF @ 2+ 2! TRUE _BF @ 1+ C!
  7 _2SEC ;
: _SAVEB ( k -- )
  DUP _BTAG + DUP @ 0< IF DUP @ 32767 AND >R SWAP _BUF R@ 1- _PUTB R> SWAP ! EXIT THEN 2DROP ;
: SAVE-BUFFERS 0 _SAVEB 2 _SAVEB _BF @ ?DUP IF FLUSH-FILE _IOR THEN ;
: EMPTY-BUFFERS _BTAG 4 ERASE ;
: FLUSH SAVE-BUFFERS EMPTY-BUFFERS ;
: _USE ( addr u -- )                    \ open that file, or make it
  FLUSH _BF @ ?DUP IF CLOSE-FILE DROP 0 _BF ! THEN
  2DUP 2 OPEN-FILE DUP -38 = IF 2DROP _MAKE ELSE _IOR NIP NIP THEN _BF ! ;
: USE ( "name" -- ) PARSE-NAME _USE ;
: _GETB ( u -- addr k flag )            \ the buffer for a block. flag: the block is there already
  _BF @ 0= IF S" BLOCKS.FB" _USE THEN
  DUP 127 U> IF -35 THROW THEN 1+
  0 BEGIN
    2DUP _BTAG + @ 32767 AND = IF NIP DUP _BLAST ! DUP _BUF SWAP TRUE EXIT THEN
  2+ DUP 4 = UNTIL 2DROP
  _BLAST @ 2 XOR DUP _BLAST ! DUP _SAVEB 0 OVER _BTAG + ! DUP _BUF SWAP 0 ;
: _BLOCK ( u read? -- addr )
  >R DUP _GETB IF DROP NIP _RDROP EXIT THEN ( u addr k )
  R> IF >R OVER _BLOCKS < IF 2DUP SWAP 0 _2SEC ELSE DUP 1024 BLANK THEN R> THEN
  ROT 1+ SWAP _BTAG + ! ;
: BLOCK ( u -- addr ) TRUE _BLOCK ;
: BUFFER ( u -- addr ) 0 _BLOCK ;
: UPDATE _BLAST @ _BTAG + DUP @ $8000 OR SWAP ! ;
: LOAD ( i*x u -- j*x ) _IN>R DUP BLK ! BLOCK 1024 _SOURCE! INTERPRET _R>IN _REFIB ;
: THRU ( i*x u1 u2 -- j*x ) 1+ SWAP DO I LOAD LOOP ;
: LIST ( u -- ) DUP SCR ! BLOCK 16 0 DO CR I 2 .R SPACE DUP 64 TYPE 64 + LOOP DROP CR ;

\ ============================================================
\  SAVE and RESTORE: the words that were made here, as a file. In it: the stamp of this ROM, HERE, the list for new words, the
\  search order with the two variables after it, the threads, and the dictionary from the ROM's words on
\ ============================================================
: _GET ( addr u fid -- ) _READ DROP ;
: _PIECE ( addr u -- ) _WHO @ _HOW @ EXECUTE ;
: _PIECES _DP 2 _PIECE _CUR 1 _PIECE _ORDER 22 _PIECE _THREADS 256 _PIECE _FENCE @ HERE OVER - _PIECE ;
: SAVE ( "name" -- )
  PARSE-NAME _MAKE _WHO ! ['] _WRITE _HOW ! _STAMP 2 _PIECE _PIECES _WHO @ CLOSE-FILE _IOR ;
: RESTORE ( "name" -- )
  PARSE-NAME _OPEN _WHO ! ['] _GET _HOW ! PAD 2 _PIECE PAD @ _STAMP @ - IF -263 THROW THEN
  ['] _PIECES CATCH IF COLD THEN        \ (half of it read: what is there is no dictionary any more)
  _WHO @ CLOSE-FILE DROP _START @ ?DUP IF EXECUTE THEN ;
: AUTOSTART ( xt -- ) _START ! ;

\ ============================================================
\  Looking around
\ ============================================================
: .S ." <" DEPTH _N. ." > " DEPTH BEGIN DUP 0> WHILE DUP PICK . 1- REPEAT DROP ;

: _H. ( u n -- )                        \ n digits, in hex
  BASE @ HEX 2>R 0 <# 2R@ DROP 0 DO # LOOP #> TYPE SPACE 2R> BASE ! DROP ;
: DUMP ( addr u -- )                    \ 16 bytes on a line, and what they are as characters
  BEGIN DUP 0> WHILE
    CR OVER 4 _H. OVER 16 0 DO DUP I + C@ 2 _H. LOOP
    16 0 DO DUP I + C@ 127 AND DUP BL 127 WITHIN 0= IF DROP 46 THEN EMIT LOOP DROP
    16 /STRING
  REPEAT 2DROP CR ;

\ ---- SEE shows a word's row: one basic word on a line, with its address. _KINDS says which bytes have something behind them, how
\      to show that, and what to call them: IF and not _0BRANCH. How: a word ( addr -- addr2 ), where addr2 is what comes
\      after it, or 0 at the end. The numbers of those words in the ROM's table of rows are in the text
: _NAMED ( xt -- nt | 0 )
  _THREADS 256 OVER + SWAP DO
    I @ BEGIN ?DUP WHILE 2DUP _NT>XT DROP = IF NIP UNLOOP EXIT THEN 2+ @ REPEAT
  2 +LOOP DROP 0 ;
: _.XT ( xt -- ) DUP _NAMED ?DUP IF NIP NAME>STRING TYPE ELSE U. THEN ;
: _.TO ( addr -- ) DUP _N @ U> IF DUP _N ! THEN 4 _H. ;     \ a jump. _N: how far ahead the farthest one goes
: _ROW>XT ( n -- xt ) DUP _ROWL + C@ SWAP _ROWH + C@ 8 LSHIFT OR ;
: _K1 COUNT . ;                         \ a number of one byte,
: _K2 DUP @ . 2+ ;                      \ and of two
: _K" COUNT 2DUP TYPE 34 EMIT + ;       \ a text
: _KCALL DUP @ _.XT 2+ ;                \ another word
: _KROW COUNT _ROW>XT _.XT ;            \ the same in the ROM's short way
: _KJ1 DUP 1- OVER C@ + _.TO 1+ ;       \ a jump ahead in one byte: how far
: _KJ2 _KJ1 1+ ;                        \ and a spare byte
: _KBACK DUP 1- OVER C@ + 256 - 4 _H. 1+ ;
: _KJUMP DUP @ _.TO 2+ ;                \ a jump to an address
: _KCELL COUNT $FE00 + 4 _H. ;
: _KVAR COUNT =KVARS + 4 _H. ;
: _KCON _K2 DROP 0 ;                    \ what CONSTANT and so on make has nothing after it
: _KDEFER _KCALL DROP 0 ;
: _KEND DROP 0 ;
: _KDOES @ ;                            \ go on with the words after DOES>
: _KINDS KINDS{ _LIT8 _K1 |_LIT _K2 |_+LIT8 _K1 + |_+LIT _K2 + |_SLIT _K" S" |_CALL _KCALL |_ROW _KROW |_BRANCH _KJ2 ELSE |_0BRANCH _KJ2 IF |_0SKIP _KJ1 IF
|_BACK _KBACK AGAIN |_0BACK _KBACK UNTIL |_LOOP _KBACK LOOP |_JUMP _KJUMP JUMP |_0JUMP _KJUMP IF |_LOOPJ _KJUMP LOOP
|_+LOOP _KJUMP +LOOP |_DO _K DO |_?DO _KJUMP ?DO |_OF _KJUMP OF |_CELL _KCELL |_VAR _KVAR |_DOVAR _KEND CREATE |_DOCON _KCON CONSTANT
|_DOVAL _KCON VALUE |_DODEFER _KDEFER DEFER |_DODOES _KDOES DOES> } ;
: _K ;
: _SEE1 ( addr -- addr2 | 0 )
  CR DUP 4 _H. DUP 1+ SWAP C@ _KINDS _FINDROW DUP IF
    ROT DROP OVER C@ >R 1 /STRING TYPE R> _ROW>XT EXECUTE EXIT
  THEN 2DROP
  DUP _.XT ['] EXIT = IF DUP _N @ U> IF DROP 0 THEN THEN ;     \ an EXIT that no jump goes past is the end
: SEE ( "name" -- )
  ' DUP 256 U< IF DROP ." In machine code" EXIT THEN
  0 _N ! BEGIN _SEE1 ?DUP 0= UNTIL CR ;
