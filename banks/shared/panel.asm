; ============================================================
;  The panel: 8 digits, 16 lamps and 24 keys. A ROM takes this file in: INCLUDE panel.asm.
;  docs/panel.md has the wiring, the keys' numbers and what goes over the wires.
;
;  One chip on the panel, a TM1638, lights the digits and scans the keys by itself. It listens
;  on three wires, and one cell holds them:
;       PANEL written    bit 0  data: 0 pulls the wire low, 1 lets go of it
;                        bit 1  clock
;                        bit 2  select: low while we talk to the chip
;       PANEL read       bit 7  the data wire. The other bits mean nothing
;  Every store names the cell, STA PANEL, as with the UART: docs/hardware.md says why.
;
;  What a ROM calls:
;    CALL PNINIT     once, after a reset. It looks whether there is a panel, and puts all lights out.
;                    PNON = $80: there is one. 0: there is not, and the other two then do nothing
;    CALL PNPUT      A = what to light, PNP = where. Bits 0 to 6 are the segments a to g, bit 7 the point.
;                    Where: PNSH + 2 n is digit n, from the left, 0 to 7. PNSH + 2 n + 1 is lamps 2 n and
;                    2 n + 1, in bits 0 and 1. If it is lit like that already, it takes 18 steps, and else 553
;    CALL PNKEY      A = the number of the key that is down, 0 to 23, or $FF for none: JN is "none".
;                    With two down it is the one with the lower number. A key bounces for some 5 ms,
;                    so believe it when it is the same twice, 10 ms apart. It takes 840 to 1,680 steps:
;                    0.1 to 0.2 ms
;
;  What the ROM that takes this in must give:
;    cells   PNB, PNN, PNC, PNK, PNP and PNON
;    PNSH    16 cells, one after the other: what is lit now
;    PNA0    $C0 less PNSH, as a byte
;    cells   for the ways back: RETURNS (see tools/asm.py)
; ============================================================
PANEL   = $F0

; ---- One byte each way. A = the byte to send. PNB = the byte that came. $FF lets go of the wire for
;      all eight bits, and so it is what to send in order to receive.
;
;      The lowest bit goes first. PNB is shifted right eight times: each time the bit to send falls out
;      at the bottom, and the bit that came goes in at the top. So one byte does for both.
;
;      The chip takes our bit as the clock rises, and puts out its own as the clock falls. Its clock
;      must be low for 400 ns, which is 3 steps, and high as long. Here it is low for 15 and high for 12.
        LOOSE
PNX:    STA PNB
        LDM PNN
        STI #$F8        ; -8: eight bits, counted up to 0
PNX1:   LDA PNB
        AND #1          ; the select and the clock low, and our bit on the wire
        STA PANEL
        LDA PANEL       ; the wire is bit 7,
        ADD A           ;   and now it is in the carry
        LDA PNB
        SHR A           ; in at the top, and our own bit out to the carry
        STA PNB
        LDA #1
        ADC A           ; 1 + 1 + our bit: the clock high, and the wire as it was
        STA PANEL
        INC PNN
        JNZ PNX1
        RET PNX

; ---- One command by itself. A = the command
        LOOSE
PNCMD:  STA PNC
        LDA #3
        STA PANEL       ; the select goes low, alone: then the clock starts
        LDA PNC
        CALL PNX
        LDA #7
        STA PANEL       ; and high: the chip does what it was told
        RET PNCMD

; ---- Is there a panel? Then put it all out
        LOOSE
PNINIT: LDA #6          ; pull the data wire low, and look. Then let go of it, and look again.
        STA PANEL       ;   With no panel both looks see the same: whatever was left on the bus
        LDA PANEL
        AND #$80
        STA PNON
        LDA #7
        STA PANEL
        LDA PANEL
        AND #$80
        XOR PNON
        STA PNON        ; $80 if they were not the same
        LDM PNP
        STI #PNSH
PNINI1: LML PNP         ; what is lit now: nothing
        LDA #0
        STA M+
        INC PNP
        XOR #PNSH+16
        JNZ PNINI1
        LDA PNON
        JZ  PNINI3
        LDA #$40        ; the chip wakes up with junk in it. $40: "what comes is to be lit"
        CALL PNCMD
        LDA #3
        STA PANEL
        LDA #$C0        ; $C0: "from place 0 on". It counts the places by itself
        CALL PNX
        LDM PNK
        STI #$F0        ; 16 zeros
PNINI2: LDA #0
        CALL PNX
        INC PNK
        JNZ PNINI2
        LDA #7
        STA PANEL
        LDA #$8B        ; $88: "on". And 0 to 7 for how bright: 3
        CALL PNCMD
PNINI3: RET PNINIT

; ---- Light something: A = what, PNP = where
        LOOSE
PNPUT:  STA PNC
        LML PNP
        XOR M+
        JZ  PNPUT1      ; it is lit like that
        LDA PNC
        LML PNP         ; (after LDA PNC, which moves MAR)
        STA M+
        LDA PNON
        JZ  PNPUT1
        LDA #3
        STA PANEL
        LDA PNP
        ADD #PNA0       ; $C0 and the place's number
        CALL PNX
        LDA PNC
        CALL PNX
        LDA #7
        STA PANEL
PNPUT1: RET PNPUT

; ---- Which key is down? The chip sends four bytes. Each has six keys in it, in bits 0 to 2 and
;      4 to 6. A key's number is where its bit comes in that row of 24
        LOOSE
PNKEY:  LDA PNON
        JZ  PNKEY6
        LDA #3
        STA PANEL
        LDA #$42        ; $42: "send me the keys"
        CALL PNX
        LDM PNK
        STI #0          ; PNK = the number of the first key in the next byte
PNKEY1: LDA #$FF
        CALL PNX
        LDA PNB
        AND #$77
        JNZ PNKEY2
        LDA #6
        ADDS PNK
        XOR #24
        JNZ PNKEY1
        LDM PNK         ; none
        STI #$FF
        JMP PNKEY5
        LOOSE
PNKEY2: AND #$07
        JNZ PNKEY3
        LDA #3          ; it is one of the upper three
        ADDS PNK
        LDA PNB
        SHR A           ; (what comes in at the top does no harm: only the three lowest are looked at)
        SHR A
        SHR A
        SHR A
PNKEY3: SHR A
        JC  PNKEY5
        SHR A
        JC  PNKEY4
        INC PNK
PNKEY4: INC PNK
PNKEY5: LDA #7
        STA PANEL
        LDA #$40        ; back to "what comes is to be lit", for PNPUT
        CALL PNCMD
        LDA PNK
        RET PNKEY
        LOOSE
PNKEY6: LDA #$FF
        RET PNKEY
