; ============================================================
;  The BIOS for Mike Riley's Elf/OS, as far as the ROM does it. The rest is 1802 code: software/bios.a18, and it says what this is for.
;
;  Each piece here is a trap: 1802 code comes to it by $68 and a byte (see 1802.asm). It was called with SEP 4, as everything in Elf/OS is, so at its
;  end it does what SEP 5 does: JMP SRET. What it gives back is in D and in DF, and in the 1802's registers.
; ============================================================

; ---- SEP 4, the standard call: $FFE0. Register 6 goes on the stack, high half first, and gets what the program counter, R3, was: behind the two bytes of
;      the address that stands there. R3 gets the address. D is the same afterwards, and RE's low half has it too
        PLACE $68,$30
        STC R4L,#$E0            ; (register 4 points at $FFE0 again)
        LDA DD
        STA REL
        LDA R6H
        LML R2L,#SCR            ; (as STORE in 1802.asm, but what is stored is not D)
        STA TL
        LDA R2H
        LML R2L,#SCR
        STA M+
        LDA TL
        LML R2L,#SCR
        LMH M+
        STA M+
        LDA R2L
        SUB #1
        STA R2L
        JNC SCALL1
        DEC R2H
SCALL1: LDA R2H
        LML R2L,#SCR
        STA M+
        LDA R6L
        LML R2L,#SCR
        LMH M+
        STA M+
        LDA R2L
        SUB #1
        STA R2L
        JNC SCALL2
        DEC R2H
SCALL2: LDM R3L                 ; the address's high half
        LDA M+
        LMPA
        STA TH
        LDM R3L                 ;   and its low half
        INC M+
        JZ  SCALL4
        LMPA
SCALL3: STA TL
        LDA R3L                 ; (one on from there is where to come back to)
        ADD #1
        STA R6L
        LDA R3H
        ADC #0
        STA R6H
        LDA TL
        STA R3L
        LDA TH
        STA R3H
GOR3:   STC XP,#R2L,#R2H        ; X is 2, and P is 3
        STC PP,#R3L,#R3H
        DISP
        LOOSE
SCALL4: INC M+                  ; (the two are in two pages)
        LMH A
        LML #0
        LDA M+
        JMP SCALL3

; ---- SEP 5, the way back: $FFF1. And how each trap ends
        PLACE $68,$38
        STC R5L,#$F1
SRET:   LDA DD
        STA REL
        LDA R6L
        STA R3L
        LDA R6H
        STA R3H
        LDM R2L
        INC M+
        JZ  SRETC
        LMPA
SRET1:  STA R6L
        LDM R2L
        INC M+
        JZ  SRETD
        LMPA
SRET2:  STA R6H
        JMP GOR3
        LOOSE
SRETC:  INC M+
        LMH A
        LML #0
        LDA M+
        JMP SRET1
        LOOSE
SRETD:  INC M+
        LMH A
        LML #0
        LDA M+
        JMP SRET2
        LOOSE
SAYNO:  STC DF,#$FF             ; "that did not work", or "no": DF is 1
        JMP SRET
        PLACE $68,$75           ; there is nothing to do, and that went well
SAYYES: STC DF,#0
        JMP SRET
        PLACE $68,$7A           ; there is no such thing here
        STC DD,#0
        JMP SAYNO

; ---- The terminal. The UART holds 16 characters that are on their way out, and TXN is for how many of them there is surely room
PUTC:   STA CH
        LDA TXN
        JNZ PUTC2
PUTC1:  LDA LSR                 ; none: wait until all have gone
        AND #$20
        JZ  PUTC1
        LDA #16
PUTC2:  SUB #1
        STA TXN
        LDA CH
        STA RBR
        RET PUTC
; ---- A = the next key. KBF: KB holds one that f_brktest has found
GETC:   LDA KBF
        JZ  GETC1
        STC KBF,#0
        LDA KB
        JMP GETC2
        LOOSE
GETC1:  LDA LSR
        AND #1
        JZ  GETC1
        LDA RBR
GETC2:  XOR #$7F                ; Backspace on most terminals today. In Elf/OS it is 8
        JZ  GETC3
        XOR #$7F
        RET GETC
        LOOSE
GETC3:  LDA #8
        RET GETC

        PLACE $68,$32           ; f_type: D goes out
        LDA DD
        CALL PUTC
        JMP SRET
        PLACE $68,$33           ; f_read: D = the next key. If the lowest bit of RE's high half is 1, it shows on the screen
        CALL GETC
        STA DD
        CALL ECHO
        JMP SRET
        LOOSE
ECHO:   STA CH2
        LDA REH
        AND #1
        JZ  ECHO1
        LDA CH2
        CALL PUTC
ECHO1:  RET ECHO
        PLACE $68,$37           ; f_brktest: has somebody typed Ctrl-C? DF = 1: yes. Any other key waits for f_read
        LDA KBF
        JNZ SAYYES
        LDA LSR
        AND #1
        JZ  SAYYES
        LDA RBR
        STA KB
        XOR #3
        JZ  SAYNO
        STC KBF,#1
        JMP SAYYES

; ---- A = the byte that the register points at whose low half's cell is in IXR. The register moves on
GETB:   LML IXR
        INC M+
        SUB #1
        LMPA
        JC  GETB1
        RET GETB
        LOOSE
GETB1:  STA CH2
        LML IXR
        INM
        INC M+
        LDA CH2
        RET GETB
; ---- and A goes there. (As STORE in 1802.asm)
PUTB:   STA CH2
        LML IXR
        LDA M+
        STA TL
        LML IXR
        INM
        LDA M+
        LML TL,#SCR
        STA M+
        LDA CH2
        LML TL,#SCR
        LMH M+
        STA M+
        LML IXR
        INC M+
        JNZ PUTB1
        INC M+
PUTB1:  RET PUTB

        PLACE $68,$34           ; f_msg: the text at RF, up to its 0
        STC IXR,#RFL
        JMP MSG1
        PLACE $68,$35           ; f_inmsg: the text behind the call
        STC IXR,#R6L
MSG1:   CALL GETB
        JZ  MSG2
        CALL PUTC
        JMP MSG1
        LOOSE
MSG2:   STC DD,#0
        JMP SRET

; ---- f_input: a line from the keyboard to RF, with a 0 behind it. RC says how long it may be, and is that less the line afterwards. DF = 1: Ctrl-C
        PLACE $68,$36
        STC RCL,#0,#1           ; (256: the plain one)
        JMP INPL
        PLACE $68,$39
INPL:   STC IXR,#RFL
        STC CNT,#0
INPL1:  CALL GETC
        STA DD
        XOR #10                 ; (a text that is sent by a PC may have a line feed behind each return)
        JZ  INPL1
        XOR #10^13
        JZ  INPL5
        XOR #13^3
        JZ  INPL6
        XOR #3^8
        JZ  INPL3
        LDA RCL
        OR  RCH
        JZ  INPL1               ; full
        LDA RCL
        SUB #1
        STA RCL
        JNC INPL2
        DEC RCH
INPL2:  LDA DD
        CALL PUTB
        LDA DD
        CALL ECHO
        INC CNT
        JMP INPL1
        LOOSE
INPL3:  LDA CNT                 ; Backspace
        JZ  INPL1
        DEC CNT
        INC RCL
        JNZ INPL4
        INC RCH
INPL4:  LDA RFL
        SUB #1
        STA RFL
        JNC INPL7
        DEC RFH
INPL7:  LDA #8
        CALL ECHO
        LDA #32
        CALL ECHO
        LDA #8
        CALL ECHO
        JMP INPL1
        LOOSE
INPL5:  STC DF,#0
        LDA #13
        CALL ECHO
        JMP INPL8
        LOOSE
INPL6:  STC DF,#$FF
INPL8:  LDA #0
        STA DD
        CALL PUTB
        LDA RFL                 ; (RF is to point at the 0, and not behind it)
        SUB #1
        STA RFL
        JNC INPL9
        DEC RFH
INPL9:  JMP SRET

; ---- f_mul16: RC and RB, 32 bits, = RF * RD. From the top: double what there is, and if the next bit of RD is 1, add RF. RD's bits are gone afterwards
        PLACE $68,$3A
        STC RBL,#0,#0
        STC RCL,#0,#0
        STC CNT,#16
MUL1:   CALL DOUBLE             ; RB and RC
        LDA RDL
        ADDS RDL
        LDA RDH
        ADCS RDH
        JNC MUL2
        LDA RFL
        ADDS RBL
        LDA RFH
        ADCS M+
        JNC MUL2
        LDA #0
        ADCS M+
        LDA #0
        ADCS M+
MUL2:   DEC CNT
        JNZ MUL1
        JMP SRET
        LOOSE
DOUBLE: LDA RBL                 ; RB, and what falls out of it goes into RC. The last carry goes back with A = anything
        ADDS RBL
        LDA RBH
        ADCS RBH
        LDA RCL
        ADCS RCL
        LDA RCH
        ADCS RCH
        RET DOUBLE
; ---- f_div16: RB = RF / RD, and RF = what is left. The bits of RF come out of RB's top one by one, and the quotient's go in at its bottom.
;      What is left so far is in TL and TH
        PLACE $68,$3B
        LDA RDL
        OR  RDH
        JZ  DIV4
        LDA RFL
        STA RBL
        LDA RFH
        STA RBH
        STC TL,#0
        STC TH,#0
        STC CNT,#16
DIV1:   LDA RBL
        ADDS RBL
        LDA RBH
        ADCS RBH
        LDA TL
        ADCS TL
        LDA TH
        ADCS TH
        JC  DIV2                ; (17 bits: RD surely goes into it)
        LDA TL
        SUB RDL
        LDA TH
        SBB RDH
        JC  DIV3
DIV2:   LDA TL
        SUB RDL
        STA TL
        LDA TH
        SBB RDH
        STA TH
        INC RBL
DIV3:   DEC CNT
        JNZ DIV1
        LDA TL
        STA RFL
        LDA TH
        STA RFH
        JMP SRET
        LOOSE
DIV4:   STC RBL,#$FF,#$FF       ; (by 0)
        JMP SRET

        PLACE $68,$76           ; f_setbd. His waits for a key, to find out how fast the terminal is. Ours knows. $FF also says: what is typed shows
        STC REH,#$FF
        JMP SAYYES
        PLACE $68,$77           ; f_freemem: RF = the last byte that is free
        STC RFL,#$FF,#MEMTOP
        JMP SAYYES
        PLACE $68,$78           ; f_getdev: a disk and a serial line, and no clock
        STC RFL,#$05,#0
        JMP SAYYES
        PLACE $68,$79           ; f_initcall: registers 4 and 5 for SEP 4 and SEP 5. It was not called with SEP 4: where to go back to is in R6
        CALL CALLS
        LDA R6L
        STA R3L
        LDA R6H
        STA R3H
        JMP GOR3
        LOOSE
CALLS:  STC R4L,#$E0,#$FF
        STC R5L,#$F1,#$FF
        RET CALLS
        PLACE $68,$72           ; f_minimon: back to the start
        JMP MENU

; ---- f_boot: sector 0 of the disk goes to $0100, and its program starts at $0106
        PLACE $68,$74
BOOT:   CALL CALLS
        STC R2L,#$F0,#0
        STC REH,#$FF
        STC R7L,#0,#0
        STC R8L,#0,#$E0
        STC RFL,#0,#1
        STC R3L,#$06,#1
        STC SDJOB,#1
        LDA #0
        JMP DISK
        LOOSE
BOOT1:  LML #6,#1
        LDA M+
        JZ  NOSYS
        STC RDL,#0,#0
        JMP GOR3

; ---- f_ideread and f_idewrite: sector R8 R7 to RF, or from there. RF is 512 further on afterwards. DF = 1: it went
;      wrong
        PLACE $68,$70
        STC SDJOB,#0
        LDA #0
        JMP DISK
        PLACE $68,$71
        STC SDJOB,#0
        LDA #7
DISK:   STA SDRW
        STC SDTRY,#2
DISK1:  LDA SDUP                ; (and here the card's routines come back to when it has been started, or has failed)
        JNZ DISK2
        CALL SDMNT
DISK2:  STC SDUP,#1
        STC C2,#ELFDISK
        LDA R8L
        JNZ DISK4               ; a disk ends after 65,536 sectors: 32 MB
        LDA R7H
        STA C3
        LDA R7L
        STA C4
        LDA RFL
        STA DPL
        LDA RFH
        STA DPH
        LDA SDRW
        CALL SDIO
        LDA #2
        ADD RFH
        STA RFH
        STC DD,#0
        LDA SDJOB
        JNZ BOOT1
        JMP SAYYES
        LOOSE
DISK3:  STC SDUP,#0             ; it did not answer as it should: once more from the start
        DEC SDTRY
        JNZ DISK1
DISK4:  LDA SDJOB
        JNZ NOCARD
        STC DD,#1
        JMP SAYNO
SDNOT:  LDA FACE                ; the card is not one of ours, or has no folders. For a whole disk that does not matter, but for a file it does
        XOR #2
        JZ  DISK2
        JMP SDNOT1
        LOOSE
SDNC:   LDA FACE                ; no card, one that is too old, or one that failed: Elf/OS tries once more, and the others say so
        XOR #2
        JZ  DISK3
        JMP SDNC1
        LOOSE
SDOLD:  LDA FACE
        XOR #2
        JZ  DISK3
        JMP SDOLD1
        LOOSE
SDFAIL: LDA FACE
        XOR #2
        JZ  DISK3
        JMP SDBAD

        LOOSE
NOCARD: SAY "No card.\r\n\0"
        JMP HALT
        LOOSE
NOSYS:  SAY "There is no Elf/OS on this card.\r\n\0"
        JMP HALT

; ---- What sd.asm asks for. It stores the sector's two bytes of checksum too, behind the sector. Here that may be somebody's memory: so the last two
;      of the 514 are left out
        MACRO SDFOLDER
        STI #F_ELF
        ENDM
        MACRO SDPTR
        ENDM
        MACRO SDDPTR
        STC DPL,#0,#>SDBUF
        ENDM
        MACRO SDGET
        LDM DPL
        LDA M+
        LMPA
        JMP \1
        ENDM
        MACRO SDPUT
        LDA SDN
        ADD #2
        LDA SDN+1
        ADC #0
        JC  SDPUT1
        LDA DPH
        LML DPL,#SCR
        STA M+
        LDA SDT
        LML DPL,#SCR
        LMH M+
        STA M+
SDPUT1: INC DPL
        JNZ SDPUT2
        INC DPH
SDPUT2:
        ENDM
        MACRO SDSTEP
        LDA SDW
        JZ  SDSTP1
        INC DPL
        JNZ SDSTP1
        INC DPH
SDSTP1:
        ENDM
        LOOSE EACH
        INCLUDE ../../shared/folders.asm
        INCLUDE ../../shared/sd.asm
