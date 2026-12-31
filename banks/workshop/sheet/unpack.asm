; ============================================================
;  UNPACK: at power-on, all that SQUEEZE packed goes to where it belongs. tools/squeeze.py says what the packed bytes mean, and why this works. This is
;  the unpacker of Prolog's ROM, with other cells: prolog-unpack.asm
; ============================================================
; ---- the cells, all of them registers that have short instructions, or beside them. Nothing else runs yet
UX      = $01                   ; (two) the number X of squeeze.py. Everything is in it
ULESS   = $03                   ; the chance of what did not happen,
UANS    = $04                   ;   and what did
UN      = $05                   ; for multiplying,
UM      = $06
UTIMES  = $07                   ;   and how many times still
UBITS   = $10                   ; the packed bits that wait. They are shifted out at the top, after them comes a 1, and then only 0. $80 is none at all
UY      = $12                   ; (two) how far back a copy comes from, less 1
; P is the question's cell, Q where the next packed byte is, E where the next unpacked one goes, and XI and YI where a copy comes from
CHANCES = $8000                 ; two pages: what is known of the questions' answers
        LDM  EL                  ; at first both are as likely
        STI  #<CHANCES
        STI  #>CHANCES
UNP1:   LDA  #$80
        STA  UBITS
        CALL UNPUT
        LDA  EL+1
        XOR  #>CHANCES+512
        JNZ  UNP1
        LDM  QL
        STI  #<PACKED
        STI  #>PACKED
        CALL UNFETCH
        STA  UX+1
        CALL UNFETCH
        STA  UX
UNP2:   CALL UNBYTE             ; a part: where it goes
        STA  EL
        CALL UNBYTE
        STA  EL+1
        XOR  #$FF
        JZ   UNP9
UNP3:   LDA  #1                 ; is it a copy? Cell 1, or 2 right after a copy
UNP4:   STA  PL
        CALL UNASK
        JC   UNP5
        CALL UNBYTE             ; no: a new byte
        CALL UNPUT
        JMP  UNP3
UNP5:   LDA  PL
        XOR  #2
        JZ   UNP6
        LDA  #3                 ; from a new distance?
        STA  PL
        CALL UNASK
        JNC  UNP8
UNP6:   LDA  #$40
        CALL UNNUM
        SUB  #2
        JC   UNP2               ; (1: this part is finished)
        STA  UY
        LDA  #4                 ; six plain bits come in behind it. The 4 is a 1 that falls out at the top after just as many
        STA  UY+1
UNP7:   CALL UNBIT
        LDA  UY
        ADCS UY
        LDA  UY+1
        ADCS UY+1
        JNC  UNP7
UNP8:   LDA  #$80               ; and how many
        CALL UNNUM
        LDA  UY                  ; E - UY - 1. (UY with all its bits turned over is -UY - 1, and the carry is off: UNNUM ends with a 0)
        XOR  #$FF
        ADD  EL
        STA  XI
        LDA  UY+1
        XOR  #$FF
        ADC  EL+1
        STA  XI+1
UNP81:  LDA  XI+
        LMPA
        CALL UNPUT
        INC  XI
        JNZ  UNP82
        INC  XI+1
UNP82:  DEC  CNT
        JNZ  UNP81
        LDA  #2
        JMP  UNP4
; ---- the carry = the answer to the question P
        LOOSE
UNASK:  LDA  PL+
        LMPA
        STA  ULESS               ; the chance of a 1. If it is a 1, X's low byte is less than that
        LDA  UX
        SUB  ULESS
        JC   UNAS1
        STA  UX                  ; a 0: less the chance, and what did not happen is the 1
        LDA  #0
        JMP  UNAS2
UNAS1:   LDA  #0                 ; a 1: what did not happen is the 0, and its chance is 256 less this one
        SUB  ULESS
        STA  ULESS
        LDA  #1
UNAS2:   STA  UANS
        LDA  ULESS               ; X = (256 - LESS) * high half + low half, which is X - LESS * high half. Multiplying: the bits of the high half leave UM at the
        STA  UN                  ;   top, and behind them the product grows, in UN and UM. Its top bit is always on, so the first round is done here
        LDA  UX+1
        ADD  A
        STA  UM
        LDA  #-7
        STA  UTIMES
UNAS3:   LDA  UN
        ADDS UN
        LDA  UM
        ADCS UM
        JNC  UNAS4
        LDA  ULESS
        ADDS UN
        JNC  UNAS4
        INC  UM
UNAS4:   INC  UTIMES
        JNZ  UNAS3
        LDA  UX
        SUB  UN
        STA  UX
        LDA  UX+1
        SBB  UM
        STA  UX+1
UNAS5:   JN   UNAS6               ; now bits come in until its top bit is on again
        CALL UNBIT
        LDA  UX
        ADCS UX
        LDA  UX+1
        ADCS UX+1
        JMP  UNAS5
UNAS6:   LDA  ULESS               ; the chance moves: what did not happen loses a 16th
        SHR  A
        SHR  A
        SHR  A
        SHR  A
        AND  #$0F
        STA  UTIMES
        LDA  ULESS
        SUB  UTIMES
        STA  ULESS
        LDA  UANS
        JZ   UNAS7
        LDA  #0
        SUB  ULESS
        STA  ULESS
UNAS7:   LDA  PL+1
        LML  PL,#PARK
        STA  M+
        LDA  ULESS
        LML  PL,#PARK
        LMH  M+
        STA  M+
        LDA  UANS
        SHR  A
        RET  UNASK
; ---- the carry = the next bit
        LOOSE
UNBIT:  LDA  UBITS
        ADD  A
        JNZ  UNBIT1
        CALL UNFETCH            ; that was the 1 behind the last bit. It goes in behind the new byte's bits
        ADC  A
UNBIT1: STA  UBITS
        RET  UNBIT
; ---- A = the next packed byte. The carry stays as it was
        LOOSE
UNFETCH:
        LDA  QL+
        LMPA
        STA  CH
        INC  QL
        JNZ  UNFET1
        INC  QL+1
UNFET1: LDA  CH
        RET  UNFETCH
; ---- A goes to where E points, and E moves on. See PUT for how
        LOOSE
UNPUT:  STA  CH
        LDA  EL+1
        LML  EL,#PARK
        STA  M+
        LDA  CH
        LML  EL,#PARK
        LMH  M+
        STA  M+
        INC  EL
        JNZ  UNPUT1
        INC  EL+1
UNPUT1: RET  UNPUT
; ---- A = a new byte. P is a 1 and the bits that there were: when that 1 falls out at the top there are 8
        LOOSE
UNBYTE: LDM  PL
        STI  #1
        STI  #>CHANCES+256
UNBYT1: CALL UNASK
        LDA  PL
        ADC  A
        STA  PL
        JNC  UNBYT1
        LDM  PL+1                ; (all other questions are in the first page)
        STI  #>CHANCES
        RET  UNBYTE
; ---- A = CNT = a number. Its first question is A
        LOOSE
UNNUM:  STA  PL
        LDM  CNT
        STI  #1
UNNUM1: CALL UNASK
        INC  PL
        LDA  CNT
        JNC  UNNUM2
        CALL UNASK
        INC  PL
        LDA  CNT
        ADC  A
        STA  CNT
        JMP  UNNUM1
UNNUM2: RET  UNNUM
UNP9:   STC  IPL,#<PSTART,#>PSTART  ; and now the short instructions are there
        JMP  NEXT
