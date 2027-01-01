; ============================================================
;  Programs on the SD card: a list to choose from, loading, and saving. elf.asm takes this file in.
;  They are in the folder TXT of the card (docs/sd-card.md). NAME.ELF is an ELF's memory from $0000 on, and NAME.ST2 a game for the Studio II.
; ============================================================

; ---- The list, in the place of the picture: 16 names at a time, and the keys 0 to F take one of them. So it goes with the panel too.
;      PEX has the three letters behind the dot. Each entry that fits is copied into DIF, 16 bytes each, with the number of the file in the last one.
;      A = 0: none was chosen. Else PICKN is where its entry is in DIF, and its name is at NAME
PICK:   SAY "~Looking on the card ...\0"
        CALL FLUSH
        CALL SDMNT
PICK1:  LDA #DIF
        CALL ZERO
        STC SAT,#0
PICK2:  CALL FITS
        JNZ PICK3
        LDA SLOT
        STA TL
        LDA SAT
        ADD #15
        STA TH
        LDA TL
        LML TH,#DIF
        STA M+
        LDA #16
        ADDS SAT
        JZ  PICK4               ; (16 of them)
PICK3:  CALL SDNXT
        JNZ PICK2
PICK4:  STC SAT,#0              ; now the screen
PICK5:  LDA SAT
        SHR A
        SHR A
        SHR A
        SHR A
        AND #$0F
        ADD #TOP
        STA GR
        STC GC,#1
        CALL GOTO
        LML SAT,#DIF
        LDA M+
        JZ  PICK8
        LDA #' '
        CALL OUTC
        LDA #' '
        CALL OUTC
        LDA SAT
        SHR A
        SHR A
        SHR A
        SHR A
        CALL HEX1
        LDA #' '
        CALL OUTC
        LDA #' '
        CALL OUTC
        STC CNT,#64-5
PICK6:  LML SAT,#DIF            ; the name, and spaces up to the line
        LDA M+
        JZ  PICK7
        CALL OUTC
        INC SAT
        DEC CNT
        JMP PICK6
        LOOSE
PICK8:  STC CNT,#64
PICK7:  LDA #' '
        CALL OUTC
        DEC CNT
        JNZ PICK7
        LDA SAT
        AND #$F0
        ADD #16
        STA SAT
        JNZ PICK5
        SAY "~A key from 0 to F takes one. + is more, and Esc goes back.\0"
PICK9:  CALL ASK
        XOR #27
        JZ  PICKNO
        XOR #27^'+'
        JZ  PICKM
        LDA CMD
        SUB #'0'
        JC  PICK9
        SUB #10
        JC  PICK10
        SUB #7
        JC  PICK9
        SUB #6
        JNC PICK9
        ADD #6
PICK10: ADD #10
        ADD A
        ADD A
        ADD A
        ADD A
        STA PICKN
        LML PICKN,#DIF
        LDA M+
        JZ  PICK9               ; (there is none)
        LDA PICKN
        STA SAT
        STC CNT,#NAME
PICK11: LML SAT,#DIF
        LDA M+
        LML CNT,#MISC
        STA M+
        INC SAT
        INC CNT
        XOR #NAME+13
        JNZ PICK11
        LDA #1
PICKNO: STA TH
        SAY "~\0"
        LDA TH
        RET PICK
        LOOSE
PICKM:  LDA SLOT                ; more: on from there, or once more from the start
        JZ  PICKM1
        CALL SDNXT
        JNZ PICK1
PICKM1: CALL SDMNT/SDDIR
        JMP PICK1
; ---- Is the entry that SLOT, DSEC and DOFF are at a file with our ending? A = 0: yes, and it is in DIF at SAT
        LOOSE
FITS:   STC CNT,#0
        STC TH,#0               ; TH = where the letters behind the dot are
FITS1:  LDA DOFF
        ADD CNT
        LML A
        LMH #>SDBUF
        LDA M+
        STA CH
        LDA SAT
        ADD CNT
        STA TL
        LDA CH
        LML TL,#DIF
        STA M+
        XOR #'.'
        JNZ FITS2
        LDA TL
        STA TH
FITS2:  INC CNT
        XOR #16
        JNZ FITS1
        LDA TH
        JZ  FITS4
        STC CNT,#PEX
FITS3:  INC TH
        LML CNT
        LMH #$FE
        LDA M+
        LML TH,#DIF
        XOR M+
        JNZ FITS4
        INC CNT
        XOR #PEX+3
        JNZ FITS3
        LML SAT,#DIF
        LDA M+
        JZ  FITS4               ; (an entry that is free has a 0 first)
        LDA #0
        RET FITS
        LOOSE
FITS4:  LML SAT,#DIF            ; (no name in the list)
        STI #0
        LDA #1
        RET FITS
; ---- Wait for a key, from the terminal or the panel. A and CMD = it
        LOOSE
ASK:    CALL FLUSH
ASK1:   STC CMD,#0
        CALL KEYIN
        LDA PNON
        JZ  ASK2
        CALL PANELK
ASK2:   LDA CMD
        JZ  ASK1
        RET ASK

; ---- The file that was chosen is read, to DPH and DPL
        LOOSE
READF:  LDA PICKN
        ADD #14
        STA TL
        LML TL,#DIF
        LDA M+                  ; its length, the high half: half of that is how many sectors, and one for the rest
        SHR A
        AND #$7F
        ADD #1
        STA SECS
        INC TL
        LML TL,#DIF
        LDA M+                  ; its number: its first sector is 256 times that
        STA C3
        STC C4,#0
READF1: LDA #0
        CALL SDIO
        STC DPL,#0              ; (the sector's two bytes of checksum moved it on, too. A sector starts at 0 here)
        INC C4
        DEC SECS
        JNZ READF1
        RET READF

; ---- T: a program for the ELF. Afterwards it is as after L: at address 0
        LOOSE
TKEY:   STC RUNS,#0
        STC PEX,#'E',#'L'
        STC PEX+2,#'F'
        CALL PICK
        STA PAGE2
        JZ  TKEY1
        LDA PICKN
        ADD #14
        STA TL
        LML TL,#DIF
        LDA M+
        SUB #MAP
        JNC TOOBIG
        CALL EMPTY
        STC DPL,#0,#0
        CALL READF
        LDA PICKN               ; behind the program there may be what was on the card before. So there is a 0 from its end on, up to where the reading ended
        ADD #13
        STA TL
        LML TL,#DIF
        LDA M+
        STA SAT
        INC TL
        LML TL,#DIF
        LDA M+
        STA PAGE1
TKEY0:  LDA SAT
        XOR DPL
        JNZ TKEY2
        LDA PAGE1
        XOR DPH
        JZ  TKEY1
TKEY2:  LDA PAGE1
        LML SAT
        LMH A
        STI #0
        INC SAT
        JNZ TKEY0
        INC PAGE1
        JMP TKEY0
TKEY1:  CALL RESET
        JMP ELF1
        LOOSE
TOOBIG: SAY "~It is too long for the ELF.\0"
        JMP SORRY

; ---- W: save. First the name. .ELF is put behind it
WKEY:   STC RUNS,#0
        SAY "~Save it under which name? ^?25h\0"
        STC SAT,#NAME
WKEY1:  CALL ASK
        XOR #13
        JZ  WKEY4
        XOR #13^27
        JZ  WKEY9
        XOR #27^8
        JZ  WKEY3
        XOR #8^$7F
        JZ  WKEY3
        LDA CMD                 ; letters, digits, + and -
        SUB #'+'
        JC  WKEY1
        SUB #'Z'+1-'+'
        JNC WKEY1
        LDA SAT
        XOR #NAME+8
        JZ  WKEY1
        LDA CMD
        LML SAT,#MISC
        STA M+
        CALL OUTC
        INC SAT
        JMP WKEY1
        LOOSE
WKEY3:  LDA SAT                 ; one back
        XOR #NAME
        JZ  WKEY1
        DEC SAT
        SAY "\b \b\0"
        JMP WKEY1
        LOOSE
WKEY4:  LDA SAT
        XOR #NAME
        JZ  WKEY9               ; (no name)
        LML SAT,#MISC
        TEXT ".ELF\0"
; ---- How long is it? Up to the last byte that is not 0
        STC DPL,#$FF,#MAP-1
WKEY5:  LDM DPL
        LDA M+
        LMPA
        JNZ WKEY6
        DEC DPL
        XOR #$FF
        JNZ WKEY5
        DEC DPH
        XOR #$FF
        JNZ WKEY5
WKEY6:  INC DPL
        JNZ WKEY7
        INC DPH
WKEY7:  LDA DPL
        STA LENL
        LDA DPH
        STA LENH
; ---- The entry of that name, or else a free one
        CALL FLUSH
        CALL SDMNT
        STC SDNB,#0
        CALL PUTNAM
        CALL SDFND
        JZ  WKEY8
        CALL SDMNT/SDDIR
        STC SDNB,#12
        CALL SDFND
        JZ  WKEY8
        SAY "~The card is full.\0"
        JMP SORRY
; ---- The bytes first, and the entry when they are there
WKEY8:  LDA SLOT
        STA C3
        STC C4,#0
        STC DPL,#0,#0
        LDA LENH
        SHR A
        AND #$7F
        ADD #1
        STA SECS
WKEY8A: LDA #7
        CALL SDIO
        STC DPL,#0
        INC C4
        DEC SECS
        JNZ WKEY8A
        CALL SDDIO/SDDRD
        CALL PUTNAM
        STC TL,#0
WKEY8B: LML TL,#>SDNAME
        LDA M+
        STA CH
        LDA DOFF
        ADD TL
        STA TH
        LDA CH
        LML TH,#>SDBUF
        STA M+
        INC TL
        XOR #13
        JNZ WKEY8B
        INC TH                  ; behind the name is its length, in three bytes
        LDA LENL
        LML TH,#>SDBUF
        STA M+
        INC TH
        LDA LENH
        LML TH,#>SDBUF
        STA M+
        STI #0
        LDA #7
        CALL SDDIO
        SAY "~^?25lSaved.\0"
        JMP FRAME2
        LOOSE
WKEY9:  SAY "~^?25l\0"
        JMP FRAME2
; ---- The name goes to where SDFND looks for it. Behind it there are zeros
        LOOSE
PUTNAM: STC TL,#0
        STC CH,#1
PUTN1:  LDA TL
        ADD #NAME
        LML A
        LMH #MISC
        LDA M+
        STA TH
        LDA CH                  ; (once a 0 has come, only zeros follow)
        JZ  PUTN2
        LDA TH
        STA CH
PUTN2:  LDA CH
        LML TL,#>SDNAME
        STA M+
        INC TL
        XOR #13
        JNZ PUTN1
        RET PUTNAM

; ---- What can go wrong. A key goes back to the menu, and the program is still there
        LOOSE
SDNC1:  SAY "~No card.\0"
        JMP SORRY
SDOLD1: SAY "~Old card: it has to be SDHC or SDXC, 4 GB and up.\0"
        JMP SORRY
SDNOT1: SAY "~Not formatted: see docs/sd-card.md.\0"
        JMP SORRY
SDBAD:  SAY "~The card does not work.\0"
SORRY:  SAY " A key goes back.\0"
        CALL ASK
        JMP MENU
