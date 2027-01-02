; ============================================================
;  What made a 6502 a Commodore PET: a screen of 40 x 25 signs at $8000, 60 interrupts a second, a keyboard of 74 keys behind the
;  ports at $E810, and a disk drive. docs/pet.md says how to use it. 6502.asm takes this file in.
;
;  MOST OF THIS PET IS 6502 CODE, and it is on the card: software/pet/system.asm. On a real one there were two empty sockets, $9000 to
;  $AFFF, and that is where it lives. The PET cannot tell, for what it does is done between two of its own instructions. Here is only what
;  has to be quick:
;
;  1. A TICK, some 2,000 times a second. kim1.asm says what that is, and how it is counted. At each of them PTICK gives the serial line its
;     next characters, takes what has been typed, looks at one of the 25 lines of the screen, and lets the timers run.
;  2. THE PSCREEN. Nobody catches what a program stores there: that would cost at every store. Each line has a number, HASH, that
;     is worked out from its 40 signs. When it is another one than the last time, something in the line has changed: then it is held against
;     the copy at $9000, sign by sign, and what differs is sent. So a screen that stands still costs 5 steps a sign, 60 times a second.
;     Two different lines can have the same number, one time in 255. So system.asm spoils one line's number at each interrupt, and
;     after less than half a second that is put right too.
;  3. THE INTERRUPT. 60 times a second the 6502 goes on at HOOK, in system.asm, as if the wire had asked. It looks at the keys,
;     and then goes where $FFFE says, as a 6502 does. If the program has turned interrupts off, this one waits.
;
;  THE CHIPS. What they say stands in the RAM at $E8xx, and a program finds it there, by whatever way it looks. Three are made when they are read,
;  if the instruction names the address: the keys of a row, and the low halves of two timers.
; ============================================================
PET     = $E8                   ; the page of its ports

; ---- its memory, as far as this ROM knows it. system.asm has the same list
PSCREEN  = $80                   ; the page where the screen begins
SHADOW  = $10                   ;   and how many pages behind it the copy is: $9000
CHT     = $94                   ; the page that says for each of the 256 signs what the terminal is sent for it,
CHT2    = $95                   ;   and the second byte of it, in UTF-8
RING    = $96                   ; what waits to be sent, round and round
KEYQ    = $97                   ; what was typed, as it came
SYSTEM  = $98                   ; system.asm: pages $98 to $AF, from the card
SYSEND  = $B0
HOOK    = $03                   ;   where it is to go on at an interrupt: $9803,
BADHOOK = $06                   ;   and at a code that is no instruction

; ---- page $FE: cells that the KIM-1 uses for other things. system.asm uses them too
RH      = $2A                   ; RING: where the next character goes in,
RT      = $2B                   ;   and where the next one comes out
KH      = $2C                   ; KEYQ: the same two
KTL     = $2D
LOCK    = $2E                   ; not 0: system.asm writes to the terminal itself just now
JT      = $2F                   ; the ticks until the next interrupt
JP      = $5A                   ; 1: an interrupt is due. 2: and so is the next one, as the program has them off. 3: then system.asm has had it
LN      = $5B                   ; the line that is looked at, 0 to 24,
LNL     = $5C                   ;   and where it begins
LNH     = $5D
COL     = $5E                   ; the place in it
SCL     = $5F                   ;   and its address
SCH     = $60
SIGN    = $61                   ; the sign there
CURLN   = $62                   ; where the terminal's cursor is: the line, $FF if nobody knows
CURCOL  = $63
REVON   = $64                   ; $80: what is sent now is in reverse
VTOP    = $65                   ; the first line that is shown: 0. Or 1, on a terminal with 24 lines: then the last one is to be seen
VROWS   = $66                   ; how many lines the terminal has
SUMM    = $67
WARM    = $68                   ; 1: the memory has a PET's program in it
SPN     = $69
NUMT    = $6A
NUMU    = $6B
HALF    = $6C                   ; 0 and 1: which half of the work it was
SDSAVE  = $6D                   ; not 0: the line "how this works" is on the screen, and nobody has pressed a key
BADL    = $6E                   ; where a code was that is no instruction. Two cells
PTLOOK  = 70                    ; what it takes to hold a line against its copy, in the twos of T,
PTSIGN  = 4                     ;   and what each sign of it takes that has to be sent
SPENT   = $70                   ; what the last one took
PTCOST  = 20                    ; PTICK's own time, in the twos of T
KEYM    = $80                   ; the keys of the ten rows, as the port gives them: a 0 is a key that is down. And 6 rows that nothing is on
HASH    = $90                   ; 25 cells: a number for each line
UTF     = $A9                   ; $80: the terminal is sent UTF-8

; ---- PIAPET: a load from page $E8. TL is the low half
        LOOSE
PIAPET: LDA TL
        XOR #$10
        JZ  PIAPA
        XOR #$10^$12
        JZ  PIAROW              ; $E812: the keys of the row that $E810 names
        XOR #$12^$44
        JZ  PIAT1
        XOR #$44^$48
        JNZ PIAR9
        LDA #$20                ; $E848. (Who reads the low half puts the flag out)
        JMP PIAT2
        LOOSE
PIAT1:  LDA #$40                ; $E844
PIAT2:  CALL FLAGOFF
        LDA T                   ; the low half of a timer: what is left of this tick
        ADD A
        RET PIAR
        LOOSE
PIAROW: LML #$13,#PET           ; (and $E813 forgets that there was an interrupt)
        LDA M+
        AND #$7F
        LML #$13,#PET
        STA M+
        LML #$10,#PET
        LDA M+
        AND #15
        ADD #KEYM
        LML A,#$FE
        LDA M+
        RET PIAR

        LOOSE
PIAPA:  LML #$10,#PET           ; $E810: nothing pulls the other four wires down. (If the top one is, a PET starts with its monitor)
        LDA M+
        OR  #$F0
        RET PIAR

; ---- STOPET: a store to page $E8. VV is the byte. It is RAM, but for the flags of the timers at $E84D: a 1 that is stored there puts that one
;      out. And so does a store to a timer's high half, which starts it
        LOOSE
STOPET: LDA TL
        XOR #$4D
        JZ  STOP4
        XOR #$4D^$45
        JZ  STOP5
        XOR #$45^$49
        JZ  STOP7
        XOR #$49^$10
        JNZ STO3
        LDA VV                  ; another row of keys. They go into the RAM at $E812: a load through a pointer, and so a PEEK, asks nobody
        AND #15
        ADD #KEYM
        LML A,#$FE
        LDA M+
        LML #$12,#PET
        STA M+
        JMP STO3
STOP7:  LDA #$20
        JMP STOP6
STOP5:  LDA #$40
STOP6:  CALL FLAGOFF
        JMP STO3
        LOOSE
STOP4:  LDA VV
        CALL FLAGOFF
        JMP NEXT3
        LOOSE
FLAGOFF:
        XOR #$FF
        LML #$4D,#PET
        AND M+
        LML #$4D,#PET
        STA M+
        RET FLAGOFF

; ---- BADPET: a code that is no instruction. system.asm says where
        LOOSE
BADPET: LDA PCL
        STA BADL
        LDA PCH
        STA BADL+1
        STC PCL,#BADHOOK
        STC PCH,#SYSTEM
        JMP GO

; ---- TICKPET: a tick is over, and the 6502 is between two instructions
        LOOSE
TICKPET:
        CALL PTICK
TICKP1: LDA JP
        JZ  TICKP2
        LDA IFL
        JNZ TICKP3
        STC JP,#0
TICKP4:
        LDA PCH                 ; what a 6502 does at an interrupt. The flag B is 0, so that one can see it was no BRK
        PUSHA
        LDA PCL
        PUSHA
        CALL GETP
        XOR #$10
        PUSHA
        STC DF,#0,#4
        STC PCL,#HOOK
        STC PCH,#SYSTEM
TICKP2: JMP GO
; The program has turned its interrupts off. Mostly that is for a moment, and then this one waits. But some games never turn them on again. They
; look at the keys themselves, and on a PET those are wires, which ask nobody. So when the next one is due and this one still waits, system.asm
; gets its interrupt all the same, and sees to the keys. It sees in the flags on the stack that the PET's ROM is not to have it. But
; not if the PET is in a ROM just now, from $8000 on: when it starts, its interrupts are off as well, and system.asm can't be interrupted itself
TICKP3: LDA JP
        XOR #2
        JNZ TICKP2
        LDA PCH
        JN  TICKP2
        STC JP,#3
        JMP TICKP4

; ---- The code $02: wait for a tick, and do what is due. For whoever has nothing to do but wait: here time is not counted in a program's jumps, but as it is
        PLACE $02
        LDA IOP
        XOR #PET
        JNZ BAD
        JMP PWAIT
        LOOSE
PWAIT:  STC SPN,#50             ; (so many that the PET's clock is right while it waits for a key)
PWAIT1: LDA SPN                 ; (15 steps a turn)
        LDA SPN
        LDA SPN
        INC SPN
        JNZ PWAIT1
        STC SPENT,#0            ; (all of it was waited for)
        CALL PTICK
        NXA PCL                 ; PC goes on, and then the interrupt may come
        JMP TICKP1

; ---- The code $22: a tick has gone by. Time is counted in jumps backwards and at RTS, and that is a little less than what BASIC takes. But BASIC asks
;      for the key STOP after each statement, and prints sign by sign. So some of these stand there: software/pet/kernal.asm and system.asm
        PLACE $22
        LDA IOP
        XOR #PET
        JNZ BAD
        NXA PCL
        JMP TICKPET

; ---- The code $62: start once more, with the page that says how this works. system.asm has seen that the very first key is Esc. Here that can't be seen:
;      an arrow is an Esc too, with more behind it
        PLACE $62
        LDA IOP
        XOR #PET
        JNZ BAD
        STC SDFLD,#1
        JMP AGAIN1

; ---- PTICK: what is due at a tick. Every one counts towards the next interrupt. What else there is to do is in two halves, for every other tick:
;      a line of the screen, or the serial line, the keys and the timers
        LOOSE
PTICK:  LDA T                   ; what is done here takes time too, and no jump counts it: that much less is left until the next tick
        SUB SPENT
        STA T
        STC SPENT,#PTCOST
        JNC PTICK0
        DEC JT                  ; (more than there was: that tick is over as well)
        JNZ PTICK0
        INC JT
PTICK0: DEC JT
        JNZ PTICK1
        STC JT,#32              ; the next interrupt. (system.asm makes some of them longer)
        LDA JP
        JZ  PTICKA
        LDA #1
PTICKA: ADD #1
        STA JP
        LML #$13,#PET           ; the beam goes back to the top: bit 7 of $E813 says that it asked for an interrupt,
        LDA M+
        OR  #$80
        LML #$13,#PET
        STA M+
        LML #$40,#PET           ;   and bit 5 of $E840 is 0 for as long as it takes
        LDA M+
        AND #$DF
        JMP PTICK2
PTICK1: XOR #25
        JNZ PTICK3
        LML #$40,#PET
        LDA M+
        OR  #$20
PTICK2: LML #$40,#PET
        STA M+
PTICK3: LDA HALF
        XOR #1
        STA HALF
        JNZ PTLINE
        JMP PTREST
        LOOSE
PTREST: LDA LSR
        AND #$20
        JZ  PTKEY
        STC SPN,#256-16         ; the serial line has room for 16
PTOUT:  LDA RT
        XOR RH
        JZ  PTKEY
        LML RT,#RING
        LDA M+
        STA RBR
        INC RT
        INC SPN
        JNZ PTOUT
PTKEY:  LDA KH                  ; has somebody typed? If system.asm has not taken what is there, the rest waits in the UART, and that one
        SUB KTL                 ;   tells the terminal
        JN  PTTIME
        CALL POLL
        JZ  PTTIME
        STC KR,#0
        LDA KB
        LML KH,#KEYQ
        STA M+
        INC KH
; the timers, $E844 and $E848: 1,024 microseconds less in each. When one has come to 0 its flag goes on
PTTIME: LML #$45,#PET
        LDA M+
        SUB #4
        LML #$45,#PET
        STA M+
        JNC PTTIM1
        LDA #$40
        CALL FLAGON
PTTIM1: LML #$49,#PET
        LDA M+
        SUB #4
        LML #$49,#PET
        STA M+
        JNC PTICK9
        LDA #$20
        CALL FLAGON
PTICK9: RET PTICK

        MACRO SUM2
        ADC M+
        ADC A
        ADC M+
        ADC A
        ENDM
        MACRO SUM10
        SUM2
        SUM2
        SUM2
        SUM2
        SUM2
        ENDM
; ---- One line of the screen
        LOOSE
PTLINE: LDA LOCK
        JNZ PTICK9
        LDA RH                  ; if much is still waiting to be sent, more would only have to wait too
        SUB RT
        SUB #160
        JNC PTICK9
        LDA LNH                 ; the line's number: its 40 signs, and at each of them all is doubled, and what falls out at the top goes in
        LML LNL,#0              ;   at the bottom
        LMH A
        LDA #0
        SUM10
        SUM10
        SUM10
        SUM10
        STA SUMM
        LDA #HASH
        ADD LN
        LML A,#$FE
        LDA M+
        XOR SUMM
        JZ  PTNEXT
        JMP PTDIFF
; on to the next
PTNEXT: LDA LNL
        ADD #40
        STA LNL
        JNC PTNEX1
        INC LNH
PTNEX1: INC LN
        XOR #25
        JNZ PTICK9
        STC LN,#0,#0
        STC LNH,#PSCREEN
        JMP PTICK9
        LOOSE
FLAGON: LML #$4D,#PET
        OR  M+
        LML #$4D,#PET
        STA M+
        RET FLAGON

; ---- Something in this line is not as it was. Hold it against the copy
        LOOSE
PTDIFF: STC SPENT,#PTLOOK       ; (and that takes longer)
        STC COL,#0
        LDA LNL
        STA SCL
        LDA LNH
        STA SCH
PTD1:   LDA SCH                 ; 26 steps for a sign that is the same
        LML SCL,#0
        LMH A
        LDA M+
        STA SIGN
        LDA SCH
        ADD #SHADOW
        LML SCL,#0
        LMH A
        LDA M+
        XOR SIGN
        JZ  PTSAME
        LDA RH                  ; is there room for what this one may need? If not, the line is looked at again at the next tick
        SUB RT
        SUB #232                ; (16 characters at most)
        JNC PTICK9
        LDA SCL                 ; into the copy. (65c02.asm says why a store needs TL and TH. Between two instructions they are free)
        STA TL
        LDA SCH
        ADD #SHADOW
        STA TH
        STORE SIGN
        GIVEBACK
        CALL PSEND
PTSAME: INC SCL
        JZ  PTD3
PTD2:   INC COL
        XOR #40
        JNZ PTD1
        LDA #HASH               ; all of the line is right now: so this is its number
        ADD LN
        STA NUMU
        LDA SUMM                ; (this moves MAR, so it comes first)
        LML NUMU
        STA M+
        JMP PTNEXT
        LOOSE
PTD3:   INC SCH
        JMP PTD2

; ---- PSEND: the sign SIGN goes to the terminal, in the line LN and the column COL
        MACRO RINGIN            ; A is the next character that is sent
        LML RH,#RING
        STA M+
        INC RH
        ENDM
        LOOSE
PSEND:  LDA SPENT
        ADD #PTSIGN
        STA SPENT
        LDA LN                  ; which line of the terminal is that? Perhaps none
        SUB VTOP
        JC  PSEND9
        STA NUMU
        SUB VROWS
        JNC PSEND9
        LDA LN
        XOR CURLN
        JNZ PSGO
        LDA COL
        XOR CURCOL
        JNZ PSGO
PSEND1: LDA SIGN                ; bit 7 of a sign: it is in reverse
        AND #$80
        XOR REVON
        JNZ PSREV
PSEND2: LML SIGN,#CHT
        LDA M+
        STA NUMT
        AND UTF
        JNZ PSUTF
PSEND3: LDA NUMT
        RINGIN
        INC CURCOL
PSEND9: RET PSEND
; In UTF-8 a sign has up to four bytes. CHT has the last but one of them, and CHT2 the last. What comes before follows from it
        LOOSE
PSUTF:  LDA NUMT
        SUB #$C0
        JNC PSUTF2              ; $C0 and above is the first byte itself
        LDA #$E2                ; below $A8 it is E2
        STA NUMU
        LDA NUMT
        SUB #$A8
        JC  PSUTF1
        STC NUMU,#$9F           ;   and from there on F0 9F
        LDA #$F0
        RINGIN
PSUTF1: LDA NUMU
        RINGIN
PSUTF2: LDA NUMT
        RINGIN
        LML SIGN,#CHT2
        LDA M+
        STA NUMT
        JMP PSEND3
        LOOSE
PSREV:  LDA SIGN                ; ESC [ 7 m, or ESC [ m
        AND #$80
        STA REVON
        LDA #27
        RINGIN
        LDA #'['
        RINGIN
        LDA REVON
        JZ  PSREV1
        LDA #'7'
        RINGIN
PSREV1: LDA #'m'
        RINGIN
        JMP PSEND2
        LOOSE
PSGO:   LDA #27                 ; ESC [ line ; column H
        RINGIN
        LDA #'['
        RINGIN
        LDA NUMU
        CALL PNUM
        LDA #$3B
        RINGIN
        LDA COL
        STA CURCOL
        CALL PNUM
        LDA #'H'
        RINGIN
        LDA LN
        STA CURLN
        JMP PSEND1
; ---- A + 1 as a number, up to 99
        LOOSE
PNUM:   ADD #1
        STA NUMT
        STC NUMU,#'0'
PNUM1:  LDA NUMT
        SUB #10
        JC  PNUM2
        STA NUMT
        INC NUMU
        JMP PNUM1
PNUM2:  LDA NUMU
        XOR #'0'
        JZ  PNUM3
        LDA NUMU
        RINGIN
PNUM3:  LDA NUMT
        ADD #'0'
        RINGIN
        RET PNUM

; ---- PETUP: the start. It needs the card: system.asm is there, PET.SYS in the folder PET. And system.asm finds the rest
        LOOSE
PETUP:  STC WARM,#0             ; has the memory a PET's program in it?
        LDA SIG1
        XOR #PET
        JNZ PETUP1
        LDA SIG2
        XOR #PET^$FF
        JNZ PETUP1
        INC WARM
PETUP1: LDA SDFLD
        XOR #F_TXT
        JNZ PETUP3
        IMAGE $FF00,"\e[2;46H\0" ; the PET's screen is 40 wide: the line "how this works" goes to the right of it
        CALL SAYFF
PETUP3:
        IMAGE SDNAME,"PET.TXT\0"
        CALL STCARD
        LDA SDFLD
        STA SDSAVE
        IMAGE SDNAME,"PET.SYS\0"
        STC SDFLD,#1
        LDM C2
        STI #F_PET
        CALL STPAGE/STSEEK
        LDA SDFLD
        JZ  PETBAD              ; it is not there
        STC SDFLD,#0            ; (POLL is not to look at the first key: see the code $62. SDSAVE is not 0 if the line is there)
        STC TL,#0,#SYSTEM
PETUP2: CALL SDGET
        STORE SDT
        GIVEBACK
        INC TL
        JNZ PETUP2
        INC TH
        XOR #SYSEND
        JNZ PETUP2
        STC STON,#0
        LDM RH                  ; RH, RT, KH and KTL are 0, LOCK is 1 until system.asm is ready, and JT is 1
        STI #0
        STI #0
        STI #0
        STI #0
        STI #1
        STI #1
        STI #0                  ; (JP is not the next cell. This one is nobody's)
        STC JP,#0,#0
        STC HALF,#0
        STC LNL,#0,#PSCREEN
        STC PCL,#0,#SYSTEM
        JMP READY
; No card, or no such file. STCARD1 comes here too. There is nothing to do but to wait for RESET
        LOOSE
PETBAD: IMAGE $FF00,"\l A PET needs the card, with PET.SYS in its folder PET\0"
        CALL SAYFF
PETBA1: JMP PETBA1
