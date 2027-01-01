; ============================================================
;  XMODEM: what receiving and sending have in common. The file manager and the terminal take it in. What it asks of them is in xmodem.asm.
; ============================================================
; ---- before a file: an empty SBUF, and block 1
START:  LDM SL
        STI #<SBUF
        STI #>SBUF
        LDM SEC
        STI #0
        STI #0                  ; (ALL256)
        STI #1                  ; (NEED)
        LDM BLK
        STI #1
        LDM TRIES
        STI #0
        RET START
; ---- before a block: B is at its first byte, CNT counts them, and there is no CRC and no sum yet
AIM:    LDM BL
        STI #<BBUF
        STI #>BBUF
        LDM CRCL
        STI #0
        STI #0
        LDM SUM
        STI #0
        LDM CNTL
        STI #$80                ; $FF80 is 128 short of 0
        STI #$FF
        LDA KBLOCK
        JZ  AIM1
        LDM CNTL
        STI #0                  ; and $FC00 is 1,024
        STI #$FC
AIM1:   RET AIM
; ---- the byte in A goes into the CRC: the divisor is $11021, highest bit first
CRC:    XORS CRCH
        LDM CNTB
        STI #TENTHS-8
CRC1:   LDA CRCL
        ADDS CRCL
        LDA CRCH
        ADCS CRCH
        JNC CRC2
        LDA #$21
        XORS CRCL
        LDA #$10
        XORS CRCH
CRC2:   INC CNTB
        JNZ CRC1
        RET CRC
