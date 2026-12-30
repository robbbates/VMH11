\ MANDEL.FTH: the Mandelbrot set in whole numbers
\
\   INCLUDE MANDEL.FTH      it starts by itself
\
\ Forth has no decimal numbers unless somebody adds them, and mostly none are needed. Here ONE is 4096, and every number
\ is that many times too big. A product is then 4096 times too big once more, and */ puts that right: it multiplies and
\ divides in one go, with 32 bits in between, so nothing is lost on the way.

4096 CONSTANT ONE
: F* ( x y -- xy )   ONE */ ;

VARIABLE CX   VARIABLE CY               \ the point that is being looked at
CREATE SHADES  CHAR @ C, CHAR . C, CHAR : C, CHAR - C, CHAR = C, CHAR + C, CHAR * C, CHAR # C,

\ z = z*z + c, over and over. The point is in the set if z stays near 0: here, if it does so 24 times
: TIMES ( -- n )                        \ how often until it is gone, 24 if it is not
  0 0 24                                ( x y n )
  24 0 DO
    >R
    2DUP ABS SWAP ABS MAX ONE 2* > IF   \ further than 2 from 0 it will not come back. (Its square might not fit in 16 bits)
      R> DROP I UNLOOP NIP NIP EXIT
    THEN
    OVER DUP F*  OVER DUP F*            ( x y xx yy )
    2DUP + ONE 4 * U> IF
      2DROP R> DROP I UNLOOP NIP NIP EXIT
    THEN
    - CX @ + >R                         \ the new x
    F* 2* CY @ +                        \ the new y
    R> SWAP R>
  LOOP NIP NIP ;

: SHADE ( n -- )   DUP 24 = IF DROP SPACE ELSE 7 AND SHADES + C@ EMIT THEN ;

: MANDEL
  CR 23 0 DO
    I 11 - 430 * CY !
    76 0 DO
      I 200 * 9200 - CX !
      TIMES SHADE
    LOOP CR
  LOOP ;

MANDEL
