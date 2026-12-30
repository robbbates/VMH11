\ LIFE.FTH: John Conway's game of life, on a world that has no edge
\
\   INCLUDE LIFE.FTH        it starts by itself, with a world by chance. A key ends it
\   GLIDER LIVE             the same with a glider
\
\ A cell lives on with two or three neighbours, and a new one is born where there are three. What leaves the world
\ at one side comes in at the other.

REQUIRE GFORTH.FTH                      \ for RANDOM

64 CONSTANT WIDE   22 CONSTANT HIGH   WIDE HIGH * CONSTANT CELLS#
CREATE WORLD CELLS# ALLOT
CREATE NEXT CELLS# ALLOT                \ the world as it will be
CREATE ROWS HIGH 2 + CELLS ALLOT        \ where each row starts. One more at each end: the last row again, and the first

: SETROWS   HIGH 2 + 0 DO  I 1- HIGH + HIGH MOD WIDE * WORLD +  ROWS I CELLS + !  LOOP ;
SETROWS

: CELL@ ( x row -- n )   CELLS ROWS + @ + C@ ;  \ row 1 is the first
: 3+ ( x row -- n )                     \ this cell and the ones left and right of it
  CELLS ROWS + @ SWAP                   ( row's address, x )
  2DUP 1- WIDE 1- AND + C@ >R           \ 64 is a power of 2, so AND makes 63 of -1, and 0 of 64
  2DUP + C@ >R
  1+ WIDE 1- AND + C@  R> + R> + ;

: LIVES? ( x row -- 0 | 1 )
  2DUP CELL@ >R
  2DUP 1- 3+ >R  2DUP 3+ >R  1+ 3+ R> + R> +    \ how many live in the nine cells
  DUP 3 = IF DROP R> DROP 1 ELSE 4 = R> AND THEN ;      \ 3 of them: yes. 4 of them, and it is one: yes too

: STEP
  HIGH 1+ 1 DO  WIDE 0 DO  I J LIVES?  J 1- WIDE * I + NEXT + C!  LOOP LOOP
  NEXT WORLD CELLS# MOVE ;

CREATE LINE WIDE ALLOT
: SHOW
  0 0 AT-XY
  HIGH 0 DO
    WIDE 0 DO  J WIDE * I + WORLD + C@ IF [CHAR] O ELSE BL THEN LINE I + C!  LOOP
    LINE WIDE TYPE CR
  LOOP ;

: LIVE   PAGE  0 BEGIN  SHOW  1+ DUP . ." generations. A key ends it "  STEP  KEY? UNTIL DROP KEY DROP CR ;
: CLEAR   WORLD CELLS# ERASE ;
: CHANCE   TICKS SEED !  CELLS# 0 DO  4 RANDOM 0= 1 AND WORLD I + C!  LOOP ;
: PUT ( x y -- )   WIDE * + WORLD + 1 SWAP C! ;
: GLIDER   CLEAR  2 1 PUT  3 2 PUT  1 3 PUT  2 3 PUT  3 3 PUT ;

CHANCE LIVE
