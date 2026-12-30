\ GFORTH.FTH: words that are not in the standard, but in gforth and in many programs from the net
\
\   INCLUDE GFORTH.FTH      and then the program

DECIMAL
2 CONSTANT CELL
: ON ( addr -- ) TRUE SWAP ! ;          : OFF ( addr -- ) 0 SWAP ! ;
: BOUNDS ( addr u -- addr+u addr ) OVER + SWAP ;
: PERFORM ( addr -- ) @ EXECUTE ;
: RDROP POSTPONE R> POSTPONE DROP ; IMMEDIATE
: ENDIF POSTPONE THEN ; IMMEDIATE
: UNDER+ ( n1 n2 n3 -- n1+n3 n2 ) ROT + SWAP ;
: <= > 0= ;     : >= < 0= ;     : 0<= 0> 0= ;   : 0>= 0< 0= ;   : U<= U> 0= ;   : U>= U< 0= ;
: D<> D= 0= ;   : D> 2SWAP D< ; : DU> 2SWAP DU< ;               : D0<> D0= 0= ;
: PLACE ( addr1 u addr2 -- ) 2DUP C! 1+ SWAP MOVE ;             \ as a counted text
: +PLACE ( addr1 u addr2 -- ) 2DUP COUNT + >R DUP C@ ROT DUP >R + SWAP C! R> R> SWAP MOVE ;
: ," ( "text" -- ) [CHAR] " PARSE DUP C, HERE OVER ALLOT SWAP MOVE ;    \ a counted text, here
: PARSE-WORD PARSE-NAME ;
: TOUPPER ( char -- char ) DUP [CHAR] a [CHAR] { WITHIN 32 AND - ;
: HEX. BASE @ SWAP HEX U. BASE ! ;      : DEC. BASE @ SWAP DECIMAL . BASE ! ;
: CLEARSTACK DEPTH 0 MAX 0 ?DO DROP LOOP ;
: FORM ( -- rows columns ) 24 80 ;      \ the terminal can't be asked
: [IFDEF] POSTPONE [DEFINED] POSTPONE [IF] ; IMMEDIATE
: [IFUNDEF] POSTPONE [UNDEFINED] POSTPONE [IF] ; IMMEDIATE
: VOCABULARY ( "name" -- ) WORDLIST CREATE , DOES> @ >R GET-ORDER NIP R> SWAP SET-ORDER ;

\ there is no clock. The seconds are a number that depends on how long a key was waited for: good for a game
: TIME&DATE ( -- second minute hour day month year ) TICKS 0 0 1 1 2027 ;
VARIABLE SEED
: RND ( -- u ) SEED @ 25173 * 13849 + DUP SEED ! ;
: RANDOM ( n -- 0..n-1 ) RND UM* NIP ;
