; ============================================================
;  The free run. ROM bank 31 of power-up.bin: all five toggles on.
;
;  All 16,384 bytes are $5A, INM, which reads RAM, tells nobody, and moves MAR on by one. So PC counts through
;  the whole ROM bank for ever, and MAR through all of RAM. Nothing else has to work: no jump, no RAM, no ALU,
;  no UART.
;
;  INM is one byte and two steps: FETCH, and inm, which is step 18. A step is one tick of the 7.3728 MHz clock. So PC
;  counts once every two ticks, PC0 is a square wave of 7,372,800 / 4 = 1.8432 MHz, and each line after it
;  is half as fast as the one before. A0 to A15 are the same, from the moment that MARL and MARH
;  are in their sockets. docs/power-up.md has every frequency.
;
;  Every data line stands still here: $5A is 0 1 0 1 1 0 1 0, from D7 to D0. One that is stuck at the level
;  that it has anyway can't be seen. For those there is ROM bank 30, freerun2.asm.
; ============================================================
        FILL $5A
