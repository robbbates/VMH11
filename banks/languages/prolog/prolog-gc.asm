; ============================================================
;  The collector
;
;  The heap only grows while a program runs. When it has almost met the stack, whatever nobody can reach any more is thrown out. That is done in three steps:
;
;       1. MARK. From everywhere that something can be reached from (the arguments of the call, the trail, every frame and every choice point), each word is
;          followed, and gets a mark: a bit in a map. The map lies between the heap and the stack.
;       2. The words that stay will slide down to the start of the heap, in the order in which they lie: so "older" stays "lower", which HB and the
;          comparing of variables count on. The new address of a word is $8000 and 2 for each mark before it. So that not all of the map has to be counted each
;          time, two tables have the sum for each half page.
;       3. Every word that is reached is stored again, with its new address in it, and those of the heap at their new place.
;
;  The steps are in the core: see K_GC. Here is what has to be quick: the map, and counting in it.
; ============================================================
; ---- MAPAT: the map's byte for the word at W: R0 and R1 = where it is, A = SGN = the byte, L1 = the word's bit, and L0 = that one and those of the words before it.
;      The eight words of a byte lie side by side. The heap's address $hhll has its byte at $xxlh, so that a zero in the low half of ll starts a new byte
        LOOSE
MAPAT:  LDA W
        SHR A
        AND #7
        ADD #<LOWS
        LML A,#>LOWS
        LDA M+
        STA L0
        LDA W+1
        AND #$0F
        STA R0
        LDA W
        AND #$F0
        ORS R0
        LDA W+1
        SHR A
        SHR A
        SHR A
        SHR A
        AND #7
        ADD MAPPG
        STA R1                  ; (the carry is off now)
        LDA L0
        SHR A
        XOR L0
        STA L1
        LDA R0
        LDM R1
        LMP
        LDA M+
        STA SGN
        RET MAPAT
; ---- MARKX: the word at W gets its mark. A = 0: it had none
        LOOSE
MARKX:  CALL MAPAT
        AND L1
        JNZ MARKX9
        LDA R1
        LML R0,#>SCR
        STA M+
        LDA SGN
        OR  L1
        LML R0,#>SCR
        LMH M+
        STA M+
        LDA #0
MARKX9: RET MARKX
; ---- NXT: W = the next word after W that has a mark. A = 0: there is none
        LOOSE
NXT:    LDA #2
        ADDS W
        JNC NXT1
        INC W+1
NXT1:   LDA W
        SUB H
        LDA W+1
        SBB H+1
        JNC NXT8
        CALL MAPAT
        JZ  NXT2                ; none of the eight
        AND L1
        JZ  NXT
        RET NXT
        LOOSE
NXT2:   LDA W
        OR  #$0E
        STA W
        JMP NXT
        LOOSE
NXT8:   LDA #0
        RET NXT
; ---- NEWADR: W = what the word W will be. Only what leads to the heap changes: 2 for each mark in its half page, up to its own, and what the tables have
        LOOSE
NEWADR: LDA W+1
        JNN NEWA9
        CALL MAPAT
        LDA W                   ; the number of its half page
        ADD A
        LDA W+1
        ADC A
        STA L1
        LML L1,#>UPLO
        LDA M+
        STA L2
        LML L1,#>UPHI
        LDA M+
        STA L3
        LDA SGN
        AND L0
NEWA1:  JZ  NEWA3
        STA L0
        LDA #2
        ADDS L2
        JNC NEWA2
        INC L3
NEWA2:  LDA L0                  ; (this puts out its lowest bit)
        SUB #1
        AND L0
        JMP NEWA1
        LOOSE
NEWA3:  LDA R0                  ; the byte before it, in the same half page
        AND #$70
        JZ  NEWA4
        LDA R0
        SUB #$10
        STA R0
        LDM R1
        LMP
        LDA M+
        JMP NEWA1
        LOOSE
NEWA4:  LDA W
        AND #1
        OR  L2
        STA W
        LDA L3
        STA W+1
NEWA9:  RET NEWADR
        LOOSE
TRACED: JN  TRACE1              ; the person's own predicates are shown
        CALL RECORD
        FIELD Y,4
        JN  USER2               ; (this one is the library's)
        INTO K_TRACE
TRACE1: AND #$7F                ; this call is let through
        STA TRACE
        JMP USER2
