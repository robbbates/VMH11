\ SIEVE.FTH: BYTE's benchmark, the sieve of Eratosthenes
\
\   INCLUDE SIEVE.FTH       it starts by itself, and says 1899 primes
\
\ BYTE magazine used it to compare languages: Jim Gilbreath, "A High-Level Language Benchmark", September 1981,
\ and Jim and Gary Gilbreath, "Eratosthenes Revisited", January 1983. It finds the primes among the odd numbers
\ from 3 to 16381, ten times over, and the time for all ten is what counts. The loops are those of BYTE's own Forth version.

8190 CONSTANT SIZE
CREATE FLAGS SIZE ALLOT                 \ flag i stands for the number 2i + 3: is it still taken for a prime?

: PRIMES ( -- n )                       \ how many there are
  FLAGS SIZE 1 FILL
  0  SIZE 0 DO                          \ the count is under what the loop does
    FLAGS I + C@ IF
      I DUP + 3 +                       \ this one is prime
      DUP I +                           \ and all its multiples are not: they are that many flags apart
      BEGIN DUP SIZE < WHILE
        0 OVER FLAGS + C!
        OVER +
      REPEAT
      2DROP 1+
    THEN
  LOOP ;

: SIEVE  0  10 0 DO DROP PRIMES LOOP . ." primes" CR ;

SIEVE
