\ QUEENS.FTH: eight queens on a chess board, and none of them can take another
\
\   INCLUDE QUEENS.FTH      it starts by itself. QUEENS counts all 92 ways, and draws the first
\
\ There is one queen in each row. ROW tries the columns of its row from left to right, and for each that is free it
\ sets the queen and goes on to the next row. That is a word that calls itself: when it comes back, the queen is taken
\ off again, and the next column is tried.

8 CONSTANT N
CREATE QUEEN N ALLOT                    \ the column of the queen in each row
CREATE COLUMN N ALLOT                   \ is there a queen in this column?
CREATE UP N 2* ALLOT                    \ and in this diagonal? Along one that goes up, row + column is the same
CREATE DOWN N 2* ALLOT                  \ along one that goes down, row - column is
VARIABLE WAYS

: BOARD
  CR N 0 DO
    N 0 DO  J QUEEN + C@ I = IF ." Q " ELSE ." . " THEN  LOOP CR
  LOOP ;

: FREE? ( row col -- flag )   2DUP + UP + C@ >R  2DUP - N + DOWN + C@ >R  NIP COLUMN + C@  R> OR R> OR 0= ;
: MARK ( row col x -- )                 \ x is 1 as a queen comes, and 0 as she goes
  >R  R@ OVER COLUMN + C!  2DUP + UP + R@ SWAP C!  - N + DOWN + R> SWAP C! ;

: ROW ( row -- )
  DUP N = IF DROP  1 WAYS +!  WAYS @ 1 = IF BOARD THEN  EXIT THEN
  N 0 DO
    DUP I FREE? IF
      I OVER QUEEN + C!
      DUP I 1 MARK
      DUP 1+ RECURSE
      DUP I 0 MARK
    THEN
  LOOP DROP ;

: QUEENS   0 WAYS !  COLUMN N ERASE  UP N 2* ERASE  DOWN N 2* ERASE  0 ROW  WAYS @ . ." ways" CR ;

QUEENS
