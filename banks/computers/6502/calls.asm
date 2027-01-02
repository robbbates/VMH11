; ============================================================
;  What a 6502 program can ask this ROM for, and the SD card a byte at a time. A code that is no instruction of a 65C02 calls the ROM.
;  These eleven are here, $03 to $A3, for all of the computers, and each is described at its place. The KIM-1's monitor has more: kim1.asm.
; ============================================================

; ---- POLL: A = $80 if a key is waiting in KB, or 0. It never waits
        LOOSE
POLL:   LDA KR
        JNZ POLL9
        LDA STQR                ; does a number of the page at the start type?
        JNZ POLL3
POLL1:  LDA LSR
        AND #1
        JZ  POLL9
        LDA RBR
        STA KB
        CALL STLOWX             ; (if the line "how this works" stands on the last row, it goes)
        LDA KB
        STFIRST                 ; (only the very first key after a reset is looked at)
POLL2:  STA KB
        LDA #$80
        STA KR
POLL9:  RET POLL
        LOOSE
POLL3:  LDA IOP                 ; for the KIM-1 the monitor takes it when it wants it: PADKEY
        XOR #KIM
        JZ  POLL1
        CALL STMORE
        JNZ POLL2
        JMP POLL1

; ---- EMIT: send A. It is still in A afterwards
        LOOSE
EMIT:   STA CH
EMIT1:  LDA LSR
        AND #$20
        JZ  EMIT1
        LDA CH
        STA RBR
        RET EMIT

; ---- HEX: print A as two hex digits
        LOOSE
HEX:    STA HX
        SHR A
        SHR A
        SHR A
        SHR A
        CALL DIGIT
        LDA HX
        CALL DIGIT
        RET HEX
        LOOSE
DIGIT:  AND #15
        SUB #10
        JC  DIGIT1
        ADD #7
DIGIT1: ADD #'0'+10
        CALL EMIT
        RET DIGIT

; ============================================================
;  The codes
; ============================================================

        PLACE $03               ; print A, as it is
        LDA AA
        CALL EMIT
        NEXT1
        PLACE $13               ; A = the next key, as it was typed. Wait for it
        CALL POLL
        JNZ KEY1
        JMP GO
        PLACE $23               ; A = the key that is waiting, or 0
        CALL POLL
        JNZ KEY1
        ANSWER AA
        NEXT1
        LOOSE
KEY1:   STC KR,#0
        LDA KB
        ANSWER AA
        NEXT1

; ---- The rest are the card's. Each leaves the carry off if it went well, and on if not
        PLACE $33               ; start the card
        CALL SDSTART
        JMP CARDOK
        PLACE $43               ; get ready to read from sector A (high) X (low)
        STC SDW,#0
        JMP CARDAT
        PLACE $63               ; get ready to write there
        STC SDW,#1
CARDAT: LDA AA
        STA C3
        LDA XX
        STA C4
        STC CNTH,#0,#0
        JMP CARDOK
        PLACE $53               ; A = the next byte from the card. One sector runs on into the next
        CALL SDGET
        ANSWER AA
        JMP CARDOK
        PLACE $73               ; A is the next byte to the card
        LDA AA
        CALL SDPUT
        JMP CARDOK
        PLACE $83               ; A goes to page $FF, at Y. That page is ROM for a program: a store there does nothing. See 65c02.asm
        LDA AA
        LML YY,#LENT
        STA M+
        NEXT1
        PLACE $A3               ; from now on the card's sectors are those of folder A: folders.asm has their numbers. Starting the card
        LDA AA                  ;   goes back to our own
        STA C2
        NEXT1
        PLACE $93               ; finish the sector: read the rest of it, or fill it up with zeros
        LDA CNTL
        OR  CNTH
        JZ  CARDOK
        LDA SDW
        JNZ CLOSE1
        CALL SDGET
        JMP GO
        LOOSE
CLOSE1: LDA #0
        CALL SDPUT
        JMP GO
        LOOSE
CARDOK: STC CF,#$FF
        NEXT1
        LOOSE
SDFAIL: CALL SDX/SDOFF          ; the card is let go
        STC CNTH,#0,#0
        LDA STON
        JNZ STCARD1             ; it was for the page at the start
        STC CF,#0
        NEXT1

; ============================================================
;  The SD card, a bit at a time. This is sd.asm's way of doing it, which docs/sd-card.md walks
;  through. The difference is that nothing here keeps a sector: there is no RAM to keep one in. A byte
;  goes from the card to the 6502, or from the 6502 to the card, and the card waits in between. What a directory is, only
;  the 6502 code knows.
; ============================================================

; ---- One byte each way. A = the byte to send. A = the byte that came. CALL SDX/SDRCV sends $FF,
;      which is how a byte is fetched. CALL SDX/SDOFF lets go of the card first, and gives it 8 clocks
        LOOSE WHOLE             ; (cut in two, its loop would take 4 steps more for every bit)
SDOFF:  STC SDSEL,#$27
SDRCV:  LDA #$FF
SDX:    STA SDS
        STC SDB,#1              ; a 1 that moves left until it falls out
SDX1:   LDA MSR                 ; bit 7 is the card's line, upside down,
        ADD A                   ;   and now it is in the carry
        LDA SDS
        ADC A                   ; in at the bottom, and the top bit out to the carry
        STA SDS
        LDA SDSEL               ; $2F: flow control, select low, clock low, data low.
        SBB #0                  ;   A 1 to send takes one off: data high
        STA MCR                 ; the clock falls, and our bit is on the line
        AND #$FB
        STA MCR                 ; the clock rises: the card takes the bit
        LDA SDB
        ADD A
        STA SDB
        JNC SDX1
        LDA MSR                 ; the eighth bit of the card's
        ADD A
        LDA SDS
        ADC A
        XOR #$FF                ; (its line is upside down)
        RET SDX

; ---- Send a command. A = its first byte, and C1 to C5 are the rest. A = the card's answer XOR $FF,
;      or 0 if none came. CALL SDCMD/SDWAIT only waits, for the first byte that is not $FF, and
;      CALL SDCMD/SDWAIT0 for the first that is not SDIDLE. First 40 bytes are fetched and dropped
        LOOSE
SDCMD:  STA C0
        STC SDP,#SDPRE
SDCMD0: CALL SDX/SDRCV
        INC SDP
        XOR #C0
        JNZ SDCMD0
        STC SDSEL,#$2F          ; the card is taken hold of
SDCMD1: LML SDP                 ; (MAR = the cell SDP points at)
        LDA M+
        CALL SDX
        INC SDP
        XOR #C0+6
        JNZ SDCMD1
SDWAIT: STC SDIDLE,#$FF
SDWAIT0:
        LDA SDTS
        STA SDTO2
SDW1:   CALL SDX/SDRCV
        XOR SDIDLE
        JNZ SDW2
        INC SDTO
        JNZ SDW1
        INC SDTO2
        JNZ SDW1
SDW2:   RET SDCMD

; ---- SDGET: A = the next byte of the sector. SDPUT: A is the next byte of it. The first of a sector
;      gives the card its command, and the last sees it through
        LOOSE
SDGET:  LDA CNTL
        OR  CNTH
        JNZ SDGET1
        LDA #$51                ; command 17: read a sector
        CALL SDCMD
        XOR #$FF
        JNZ SDFAIL
        CALL SDCMD/SDWAIT       ; the card says $FE when it has found it
        XOR #$01
        JNZ SDFAIL
SDGET1: CALL SDX/SDRCV
        STA SDT
        CALL SDCOUNT
        LDA SDT
        RET SDGET
        LOOSE
SDPUT:  STA SDT
        LDA CNTL
        OR  CNTH
        JNZ SDPUT1
        LDA #$58                ; command 24: write one
        CALL SDCMD
        XOR #$FF
        JNZ SDFAIL
        CALL SDX/SDRCV          ; a byte's gap, and then $FE says that the sector follows
        LDA #$FE
        CALL SDX
SDPUT1: LDA SDT
        CALL SDX
        CALL SDCOUNT
        RET SDPUT
; ---- One more byte of the sector is done. After the last come two of checksum, which nothing looks at
        LOOSE
SDCOUNT:
        INC CNTL
        JNZ SDCNT9
        INC CNTH
        XOR #2
        JNZ SDCNT9
        STC CNTH,#0
        CALL SDX/SDRCV
        CALL SDX/SDRCV
        LDA SDW
        JZ  SDCNT1
        CALL SDCMD/SDWAIT       ; written: does the card say that it took it?
        AND #$1F
        XOR #$1A
        JNZ SDFAIL
        STC SDIDLE,#0           ; then wait while it is busy
        CALL SDCMD/SDWAIT0
        JZ  SDFAIL
SDCNT1: CALL SDX/SDOFF
        INC C4
        JNZ SDCNT9
        INC C3
SDCNT9: RET SDCOUNT

; ---- Start the card. The first command has a short wait, and a few tries: so an empty slot costs a tenth
;      of a second, and not a whole one, at every reset
        LOOSE
SDSTART:
        STC SDTS,#$FF
        STC SDN,#$F8
SDST0:  STC SDSEL,#$27          ; let go: the 40 bytes before the command are its 74 clocks
        STC C1,#0,#0            ; command 0, "go idle", with its checksum
        STC C3,#0,#0
        STC C5,#$95
        LDA #$40
        CALL SDCMD
        XOR #$FE
        JZ  SDST1               ; the answer must be 1, "idle"
        CALL SDX/SDOFF
        INC SDN
        JNZ SDST0
        JMP SDFAIL
        LOOSE
SDST1:  STC SDTS,#$C0
        STC C3,#1,#0            ; command 8: "3.3 volts", with its checksum
        STC C5,#$D5
        LDA #$48
        CALL SDCMD
        STC C1,#$40             ; commands 55 and 41, "start, and I can count in sectors", until it has
        STC C3,#0
        STC SDN,#0
SDST2:  INC SDN
        JZ  SDFAIL
        LDA #$77
        CALL SDCMD
        LDA #$69
        CALL SDCMD
        JZ  SDFAIL
        XOR #$FF
        JNZ SDST2
        LDM C1                  ; (a sector's number starts with a 0 on every card,
        STI #0
        STI #F_A1               ;   and then comes the folder: the Apple 1's, or the KIM-1's)
        LDA IOP
        XOR #KIM
        JNZ SDST3
        STC C2,#F_PTP
SDST3:
        LDA #$7A                ; command 58: does it count in sectors? One that counts in bytes is too old
        CALL SDCMD
        CALL SDX/SDRCV
        AND #$40
        JZ  SDFAIL
        RET SDSTART
