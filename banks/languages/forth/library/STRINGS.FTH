\ STRINGS.FTH: the three words of Forth 2012's string set that are not in the ROM
\
\   S" World" S" name" REPLACES             %name% in a text stands for World from now on
\   S" Hello, %name%!" PAD 80 SUBSTITUTE    ( addr u n ) the text with that put in, and how many
\                                           there were. Less than 0: there was not enough room
\   S" 50%" PAD UNESCAPE                    ( addr u ) each % twice, so SUBSTITUTE leaves it alone

VARIABLE SUBS  0 SUBS !      \ the newest name: a link, where its text is, its room, and the name

: UP ( char -- char ) DUP [CHAR] a [CHAR] { WITHIN 32 AND - ;
: SAME? ( addr1 u1 addr2 u2 -- flag )   \ as names, where case does not matter
  ROT OVER <> IF DROP 2DROP FALSE EXIT THEN
  0 ?DO COUNT UP ROT COUNT UP ROT <> IF 2DROP FALSE UNLOOP EXIT THEN LOOP 2DROP TRUE ;

: SUB? ( addr u -- node | 0 )
  SUBS BEGIN @ DUP WHILE
    >R 2DUP R@ 6 + COUNT SAME? IF 2DROP R> EXIT THEN
  R> REPEAT NIP NIP ;

: STRING, ( addr u -- ) DUP C, HERE OVER ALLOT SWAP MOVE ;

: REPLACES ( addr1 u1 addr2 u2 -- )
  2DUP SUB? ?DUP 0= IF                  \ a new name
    HERE SUBS @ , SUBS ! 0 , -1 , STRING, SUBS @
  ELSE NIP NIP THEN ( addr1 u1 node )
  2DUP 4 + @ > IF                       \ the text needs more room than it has
    HERE OVER 2+ ! 2DUP 4 + ! OVER 1+ ALLOT
  THEN
  2+ @ 2DUP C! 1+ SWAP MOVE ;

VARIABLE TO   VARIABLE ROOM   VARIABLE DONE

: PUT ( addr u -- )                     \ on to the end of the result
  DUP ROOM @ U> IF 2DROP -78 DONE ! EXIT THEN
  DUP NEGATE ROOM +! TO @ OVER TO +! SWAP MOVE ;

: %? ( addr u -- u1 )                   \ how many characters before the first %
  0 BEGIN 2DUP > WHILE 2 PICK OVER + C@ [CHAR] % <> WHILE 1+ REPEAT THEN NIP NIP ;

: NAMED ( addr u -- )                   \ between two % there was this
  DUP 0= IF 2DROP S" %" PUT EXIT THEN
  2DUP SUB? ?DUP IF NIP NIP 2+ @ COUNT PUT DONE @ 0< 0= IF 1 DONE +! THEN EXIT THEN
  S" %" PUT PUT S" %" PUT ;

: SUBSTITUTE ( addr1 u1 addr2 u2 -- addr2 u3 n )
  ROOM ! DUP TO ! >R 0 DONE !
  OVER R@ DUP ROOM @ + WITHIN  R@ 3 PICK DUP 4 PICK + WITHIN  OR IF    \ they lie over each other
    2DROP R> 0 -78 EXIT THEN
  BEGIN
    2DUP %? >R OVER R@ PUT R> /STRING ( rest, from the % on )
  DUP WHILE
    1 /STRING 2DUP %? 2DUP = IF         \ no second %
      DROP S" %" PUT PUT 0 0
    ELSE >R OVER R@ NAMED R> 1+ /STRING THEN
  REPEAT 2DROP
  R> TO @ OVER - DONE @ ;

: UNESCAPE ( addr1 u1 addr2 -- addr2 u2 )
  DUP 2SWAP OVER + SWAP ?DO
    I C@ OVER C! 1+
    I C@ [CHAR] % = IF [CHAR] % OVER C! 1+ THEN
  LOOP OVER - ;
