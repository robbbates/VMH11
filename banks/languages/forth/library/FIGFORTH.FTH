\ FIGFORTH.FTH: for programs that were written for fig-FORTH, 1978. The main difference is VARIABLE, which took a
\ number from the stack. If the program has   0 VARIABLE X   in it, this is the file

REQUIRE OLDFORTH.FTH

: VARIABLE ( n "name" -- ) CREATE , ;
: <BUILDS CREATE ;
: END POSTPONE UNTIL ; IMMEDIATE
: R POSTPONE R@ ; IMMEDIATE
: -DUP ?DUP ;                   : MINUS NEGATE ;
: DMINUS DNEGATE ;              : U/ UM/MOD ;
: M/ ( d n1 -- n2 n3 ) SM/REM ;
: M/MOD ( ud1 u1 -- u2 ud2 ) >R 0 R@ UM/MOD R> SWAP >R UM/MOD R> ;
: +- ( n1 n2 -- n3 ) 0< IF NEGATE THEN ;
: D+- ( d1 n -- d2 ) 0< IF DNEGATE THEN ;
: BLANKS BLANK ;
: TOGGLE ( addr n -- ) OVER C@ XOR SWAP C! ;
: CFA ( xt -- xt ) ;            \ fig's ' gave another address, and CFA made what EXECUTE wants of it. Our ' gives that at once
: SP! DEPTH 0 MAX 0 ?DO DROP LOOP ;
: (LINE) ( n1 n2 -- addr n3 ) BLOCK SWAP 64 * + 64 ;    \ line n1 of block n2
: .LINE (LINE) -TRAILING TYPE ;
