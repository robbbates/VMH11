\ OLDFORTH.FTH: what Forth-79 and Forth-83 called otherwise, for programs of the 1980s
\
\   INCLUDE OLDFORTH.FTH     and then the program.    A program for fig-FORTH: INCLUDE FIGFORTH.FTH
\
\ What it can't mend: a program that stores into its own words, that looks into the dictionary, or that
\ has CODE words

DECIMAL
: NOT 0= ;                      \ Forth-79's. Forth-83's is INVERT, but nearly all use it on flags
: U* UM* ;                      : U/MOD UM/MOD ;
: 2- 2 - ;                      3 CONSTANT 3
: MYSELF POSTPONE RECURSE ; IMMEDIATE
: COMPILE POSTPONE POSTPONE ; IMMEDIATE         \ (right for words that are not IMMEDIATE)
: ASCII CHAR STATE @ IF POSTPONE LITERAL THEN ; IMMEDIATE
: <CMOVE CMOVE> ;               : ENDIF POSTPONE THEN ; IMMEDIATE
: VLIST WORDS ;                 : ?TERMINAL KEY? ;
: D>S DROP ;                    : S->D S>D ;
: >< ( n1 -- n2 ) DUP 8 LSHIFT SWAP 8 RSHIFT OR ;       \ the two bytes change places

\ typing: EXPECT leaves how many in SPAN, and a 0 after them
VARIABLE SPAN
: EXPECT ( addr n -- ) OVER >R ACCEPT DUP SPAN ! R> + 0 SWAP C! ;
CREATE TIB 82 ALLOT             VARIABLE #TIB
: QUERY TIB 80 EXPECT SPAN @ #TIB ! ;
: CONVERT ( ud1 addr1 -- ud2 addr2 ) 1+ TRUE >NUMBER DROP ;

\ each vocabulary is a word list. Its name puts it first in the order, with FORTH after it
: VOCABULARY ( "name" -- ) WORDLIST CREATE , DOES> FORTH-WORDLIST SWAP @ 2 SET-ORDER ;

\ screens
: --> REFILL DROP ; IMMEDIATE           \ go on with the next block
: ;S SOURCE NIP >IN ! ; IMMEDIATE       \ no more of this one
: INDEX ( u1 u2 -- ) 1+ SWAP DO CR I 4 .R SPACE I BLOCK 64 TYPE LOOP CR ;      \ their first lines
1024 CONSTANT B/BUF             64 CONSTANT C/L
