; ============================================================
;  UNPACK: at power-on, everything that SQUEEZE packed goes to where it belongs. tools/squeeze.py says what the packed bytes mean, and why this works.
;  60,000 questions have to be answered: so everything that ASK uses is in the registers that have short instructions, whatever they are for later
; ============================================================
; S is where the next packed byte is, H where the next unpacked one goes, Y how far back a copy comes from (less 1), X where it is now
BITS    = WP                    ; the packed bits that wait. They are shifted out at the top, after them comes a 1, and then only 0. $80 is none at all
TIMES   = WP+1
LESS    = X                     ; the chance of what did not happen,
ANSWER  = X+1                   ;   and what did
                                ; W is the number X of squeeze.py. P is the question's cell, and N and M are for multiplying
CHANCES = $8000                 ; two pages: what is known of the questions' answers
        LDM  H                  ; at first both are as likely
        STI  #<CHANCES
        STI  #>CHANCES
UNP1:   LDA  #$80
        STA  BITS
        CALL UNPUT
        LDA  H+1
        XOR  #>CHANCES+512
        JNZ  UNP1
        LDM  S
        STI  #<PACKED
        STI  #>PACKED
        CALL UNFETCH
        STA  W+1
        CALL UNFETCH
        STA  W
UNP2:   CALL UNBYTE             ; a part: where it goes
        STA  H
        CALL UNBYTE
        STA  H+1
        XOR  #$FF
        JZ   UNP9
UNP3:   LDA  #1                 ; is it a copy? Cell 1, or 2 right after a copy
UNP4:   STA  P
        CALL ASK
        JC   UNP5
        CALL UNBYTE             ; no: a new byte
        CALL UNPUT
        JMP  UNP3
UNP5:   LDA  P
        XOR  #2
        JZ   UNP6
        LDA  #3                 ; from a new distance?
        STA  P
        CALL ASK
        JNC  UNP8
UNP6:   LDA  #$40
        CALL UNNUM
        SUB  #2
        JC   UNP2               ; (1: this part is finished)
        STA  Y
        LDA  #4                 ; six plain bits come in behind it. The 4 is a 1 that falls out at the top after just as many
        STA  Y+1
UNP7:   CALL UNBIT
        LDA  Y
        ADCS Y
        LDA  Y+1
        ADCS Y+1
        JNC  UNP7
UNP8:   LDA  #$80               ; and how many
        CALL UNNUM
        LDA  Y                  ; X = H - Y - 1. (Y with all its bits turned over is -Y - 1, and the carry is off: UNNUM ends with a 0)
        XOR  #$FF
        ADD  H
        STA  X
        LDA  Y+1
        XOR  #$FF
        ADC  H+1
        STA  X+1
UNP81:  LDA  X+
        LMP
        LDA  M+
        CALL UNPUT
        INC  X
        JNZ  UNP82
        INC  X+1
UNP82:  DEC  CNT
        JNZ  UNP81
        LDA  #2
        JMP  UNP4
; ---- the carry = the answer to the question P
        LOOSE
ASK:    LDA  P+
        LMP
        LDA  M+
        STA  LESS               ; the chance of a 1. If it is a 1, W's low byte is less than that
        LDA  W
        SUB  LESS
        JC   ASK1
        STA  W                  ; a 0: less the chance, and what did not happen is the 1
        LDA  #0
        JMP  ASK2
ASK1:   LDA  #0                 ; a 1: what did not happen is the 0, and its chance is 256 less this one
        SUB  LESS
        STA  LESS
        LDA  #1
ASK2:   STA  ANSWER
        LDA  LESS               ; W = (256 - LESS) * high half + low half, which is W - LESS * high half. Multiplying: the bits of the high half leave M at the
        STA  N                  ;   top, and behind them the product grows, in N and M. Its top bit is always on, so the first round is done here
        LDA  W+1
        ADD  A
        STA  M
        LDA  #-7
        STA  TIMES
ASK3:   LDA  N
        ADDS N
        LDA  M
        ADCS M
        JNC  ASK4
        LDA  LESS
        ADDS N
        JNC  ASK4
        INC  M
ASK4:   INC  TIMES
        JNZ  ASK3
        LDA  W
        SUB  N
        STA  W
        LDA  W+1
        SBB  M
        STA  W+1
ASK5:   JN   ASK6               ; now bits come in until its top bit is on again
        CALL UNBIT
        LDA  W
        ADCS W
        LDA  W+1
        ADCS W+1
        JMP  ASK5
ASK6:   LDA  LESS               ; the chance moves: what did not happen loses a 16th
        SHR  A
        SHR  A
        SHR  A
        SHR  A
        AND  #$0F
        STA  TIMES
        LDA  LESS
        SUB  TIMES
        STA  LESS
        LDA  ANSWER
        JZ   ASK7
        LDA  #0
        SUB  LESS
        STA  LESS
ASK7:   LDA  P+1
        LML  P,#>SCR
        STA  M+
        LDA  LESS
        LML  P,#>SCR
        LMH  M+
        STA  M+
        LDA  ANSWER
        SHR  A
        RET  ASK
; ---- the carry = the next bit
        LOOSE
UNBIT:  LDA  BITS
        ADD  A
        JNZ  UNBIT1
        CALL UNFETCH            ; that was the 1 behind the last bit. It goes in behind the new byte's bits
        ADC  A
UNBIT1: STA  BITS
        RET  UNBIT
; ---- A = the next packed byte. The carry stays as it was
        LOOSE
UNFETCH:
        LDA  S+
        LMP
        LDA  M+
        STA  CH
        INC  S
        JNZ  UNFET1
        INC  S+1
UNFET1: LDA  CH
        RET  UNFETCH
; ---- A goes to where H points, and H moves on. See POKE for how
        LOOSE
UNPUT:  STA  CH
        LDA  H+1
        LML  H,#>SCR
        STA  M+
        LDA  CH
        LML  H,#>SCR
        LMH  M+
        STA  M+
        INC  H
        JNZ  UNPUT1
        INC  H+1
UNPUT1: RET  UNPUT
; ---- A = a new byte. P is a 1 and the bits that there were: when that 1 falls out at the top there are 8
        LOOSE
UNBYTE: LDM  P
        STI  #1
        STI  #>CHANCES+256
UNBYT1: CALL ASK
        LDA  P
        ADC  A
        STA  P
        JNC  UNBYT1
        LDM  P+1                ; (all other questions are in the first page)
        STI  #>CHANCES
        RET  UNBYTE
; ---- A = CNT = a number. Its first question is A
        LOOSE
UNNUM:  STA  P
        LDM  CNT
        STI  #1
UNNUM1: CALL ASK
        INC  P
        LDA  CNT
        JNC  UNNUM2
        CALL ASK
        INC  P
        LDA  CNT
        ADC  A
        STA  CNT
        JMP  UNNUM1
UNNUM2: RET  UNNUM
UNP9:
