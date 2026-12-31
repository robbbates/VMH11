; ============================================================
;  A Z80 that has just been switched on: the table of flags, and the cells that z80.asm counts on. This is no routine:
;  the ROM takes it in where it starts, and goes on after it
; ============================================================
; PTAB: for every byte, its sign in bit 7, and 4 if its parity is even. That is what a
; Z80 has in its flags' byte for sign and parity.
; The byte is folded on to itself with rotates and XORs until one bit is the XOR of all eight
        STC VV,#0
COLD1:  LDA VV
        SHR A
        XOR VV
        STA WL                  ; each bit XOR its neighbour
        SHR A
        SHR A
        XOR WL
        STA WL                  ; each XOR three neighbours
        SHR A
        SHR A
        SHR A
        SHR A
        XOR WL                  ; and bit 0 is all eight
        XOR #1
        AND #1
        ADD A
        ADD A
        STA WL
        LDA VV
        AND #$80
        OR  WL
        LML VV,#>PTAB
        STA M+
        INC VV
        JNZ COLD1
        AT  PTAB                ; and 0 has the zero flag as well
        STI #$44
        STC CF,#0               ; the flags: something that an instruction could have left
        STC ZR,#0,#K_LOG
        STC XWHICH,#0,#0        ; and the other set's flags
        STC AONE+3,#K_LOG,#0
        STC II,#0,#0            ; I and R are 0 after a reset
        STC RTOP,#0
        LDM MASKS               ; the eight single bits, for $DD $CB
        STI #$01
        STI #$02
        STI #$04
        STI #$08
        STI #$10
        STI #$20
        STI #$40
        STI #$80
