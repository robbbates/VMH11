\ HANOI.FTH: the towers of Hanoi. A word that uses itself
\
\   INCLUDE HANOI.FTH       and then, for a tower of 4 discs:   4 HANOI
\
\ To move a tower, move all but its lowest disc out of the way, move that disc, and put the rest on it again.
\ The three pegs are the numbers 1, 2 and 3. So the peg that is neither FROM nor TO is 6 less both.

VARIABLE MOVES

: DISC ( from to -- )   1 MOVES +!  SWAP 0 .R ." -" 0 .R SPACE ;
: OTHER ( from to -- from to other )   2DUP + 6 SWAP - ;

: TOWER ( n from to -- )
  ROT DUP 0= IF DROP 2DROP EXIT THEN    ( from to n )
  1- >R                                 \ how many lie on the lowest disc
  OTHER >R OVER R> R@ ROT ROT RECURSE   \ those go from FROM to OTHER
  2DUP DISC                             \ the lowest disc
  OTHER ROT DROP SWAP R> ROT ROT RECURSE ;      \ and those from OTHER to TO

: HANOI ( n -- )   0 MOVES !  CR 1 3 TOWER  CR MOVES @ . ." moves" CR ;
