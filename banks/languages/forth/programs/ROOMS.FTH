\ ROOMS.FTH: a language for adventures, and a small adventure that is written in it
\
\   INCLUDE ROOMS.FTH       it says how it goes on
\
\ This is how a Forth program is meant to grow: first the words that the subject needs, and then the subject in those
\ words. Everything above the line of stars is the language, some 30 lines of it. Everything under it hardly looks
\ like a program any more. And there is no part that reads what the player types: Forth does that already. N, TAKE and
\ LOOK are words like all others, and so is LAMP.

\ ---- a room: four ways out, and the word that says what it looks like
VARIABLE HERE-IS                        \ the room that the player is in
: ROOM ( "name" -- )   CREATE 0 , 0 , 0 , 0 , 0 ,  DOES> HERE-IS ! ;    \ its name goes there
: THE ( "name" -- room )   ' >BODY ;    \ the room itself, without going there
: WAY ( room n -- addr )   CELLS + ;
: PATH ( room1 room2 way -- )           \ from room1 to room2, and back by the opposite way. 0 and 1 are opposites, and 2 and 3
  >R  2DUP SWAP R@ WAY !  R> 1 XOR WAY ! ;
0 CONSTANT NORTHWARD   1 CONSTANT SOUTHWARD   2 CONSTANT EASTWARD   3 CONSTANT WESTWARD
: LOOKS ( xt room -- )   4 WAY ! ;

\ ---- a thing: where it is, and its name. In room 0 is what the player carries
VARIABLE THINGS   0 THINGS !            \ all things, each with where the one before it is
: THING ( room "name" -- )
  >IN @ >R  CREATE  HERE THINGS @ , THINGS !  ,
  R> >IN !  PARSE-NAME DUP C,  HERE SWAP DUP ALLOT MOVE  ALIGN ;        \ the name is read twice: CREATE takes it, and here it is kept as text
: WHERE ( thing -- addr )   CELL+ ;
: .THING ( thing -- )   2 CELLS + COUNT TYPE ;
: .THINGS ( room -- )                   \ all that is in it
  THINGS @ BEGIN DUP WHILE  2DUP WHERE @ = IF CR ."   " DUP .THING THEN  @ REPEAT 2DROP ;
: HERE? ( thing -- flag )   WHERE @ HERE-IS @ = ;
: GOT? ( thing -- flag )   WHERE @ 0= ;

\ ---- what a player can say
DEFER AFTER                             \ the story's own rules: done after each move
: LOOK   CR HERE-IS @ 4 WAY @ EXECUTE  HERE-IS @ .THINGS CR ;
: GO ( way -- )   HERE-IS @ SWAP WAY @ ?DUP IF HERE-IS ! LOOK AFTER ELSE ." There is no way." CR THEN ;
: N NORTHWARD GO ;   : S SOUTHWARD GO ;   : E EASTWARD GO ;   : W WESTWARD GO ;
: TAKE ( "thing" -- )   ' EXECUTE DUP HERE? IF 0 SWAP WHERE ! ." Taken." ELSE DROP ." It is not here." THEN CR ;
: DROPS ( "thing" -- )   ' EXECUTE DUP GOT? IF HERE-IS @ SWAP WHERE ! ." Dropped." ELSE DROP ." You haven't got it." THEN CR ;
: INVENTORY   ." You carry:" 0 .THINGS CR ;

\ ************************************************* the adventure

ROOM PORCH   ROOM HALL   ROOM CELLAR   ROOM STUDY

THE PORCH  THE HALL    NORTHWARD PATH
THE HALL   THE STUDY   EASTWARD  PATH
THE HALL   THE CELLAR  WESTWARD  PATH

THE HALL   THING LAMP
THE CELLAR THING KEYRING
THE STUDY  THING CHEST

:NONAME ." You stand on the porch of an old house. The door is to the north." ; THE PORCH LOOKS
:NONAME ." A hall. It smells of dust. Doors lead east and west, and south is the porch." ; THE HALL LOOKS
:NONAME ." A study, with books up to the ceiling. The hall is west." ; THE STUDY LOOKS
:NONAME LAMP GOT? IF ." Your lamp shows a cellar. The stairs go up to the east."
                  ELSE ." It is dark. You feel stairs that go up to the east. A lamp would help." THEN ; THE CELLAR LOOKS

: OPEN ( "thing" -- )
  ' EXECUTE CHEST <> IF ." That does not open." CR EXIT THEN
  CHEST HERE? 0= IF ." It is not here." CR EXIT THEN
  KEYRING GOT? IF ." The third key fits. In the chest is a note: 'The program is yours now. Add a room.'"
              ELSE ." It is locked." THEN CR ;

\ (THE reads a name, so it has to work now, while this is compiled: [ and ] are for that)
:NONAME HERE-IS @ [ THE CELLAR ] LITERAL = LAMP GOT? 0= AND IF ." Something runs over your foot." CR THEN ; IS AFTER

CR .( N S E W go somewhere. LOOK, INVENTORY, TAKE LAMP, DROPS LAMP, OPEN CHEST ) CR
PORCH LOOK
