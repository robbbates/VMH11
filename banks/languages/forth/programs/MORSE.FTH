\ MORSE.FTH: a table that reads like what it means
\
\   INCLUDE MORSE.FTH       and then:   MORSE SOS VMH11
\
\ CREATE and DOES> make words that make words. LETTER is one: each line of the table below is a call of it, and
\ leaves a letter and its dots and dashes in memory. No other part of the program has to know how they are kept.

CREATE CODES 128 CELLS ALLOT   CODES 128 CELLS ERASE    \ for each character, where its code is, and 0 if it has none

: LETTER ( "letter" "code" -- )
  CHAR CELLS CODES +  HERE SWAP !       \ the code comes here, and the table says so
  BL WORD COUNT DUP C,  HERE SWAP DUP ALLOT MOVE  ALIGN ;

LETTER A .-     LETTER B -...   LETTER C -.-.   LETTER D -..    LETTER E .      LETTER F ..-.   LETTER G --.
LETTER H ....   LETTER I ..     LETTER J .---   LETTER K -.-    LETTER L .-..   LETTER M --     LETTER N -.
LETTER O ---    LETTER P .--.   LETTER Q --.-   LETTER R .-.    LETTER S ...    LETTER T -      LETTER U ..-
LETTER V ...-   LETTER W .--    LETTER X -..-   LETTER Y -.--   LETTER Z --..
LETTER 0 -----  LETTER 1 .----  LETTER 2 ..---  LETTER 3 ...--  LETTER 4 ....-
LETTER 5 .....  LETTER 6 -....  LETTER 7 --...  LETTER 8 ---..  LETTER 9 ----.

: UPPER ( char -- char )   DUP [CHAR] a [CHAR] { WITHIN IF 32 - THEN ;
: SEND ( char -- )   UPPER 127 AND CELLS CODES + @ ?DUP IF COUNT TYPE THEN SPACE ;
: MORSE ( "text" -- )   13 PARSE  CR 0 ?DO DUP I + C@ SEND LOOP DROP CR ;
