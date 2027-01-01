; ============================================================
;  Files on an SD card. Both ROMs take this file in: INCLUDE sd.asm.
;  docs/sd-card.md has the wiring, the layout of a card, and a walk-through of what goes
;  over the wires.
;
;  The card is on J3, on four of the UART's spare pins. Each pin is upside down: a 1 in
;  its bit is a low pin.
;       MCR bit 0, /DTR    data to the card       MCR bit 3, /OUT2    select, low to talk
;       MCR bit 2, /OUT1   clock                  MSR bit 7, /DCD     data from the card
;  MCR also holds flow control, $22, and every byte stored there has it. And every store
;  names the cell, STA MCR, as docs/hardware.md asks.
;
;  What the ROM that takes this in must give:
;    cells   SDS, SDB, SDSEL, SDP, SDTO (two), SDIDLE, SDN (two), SDW, SDT, SDNB,
;            SDQ and SDJ (one after the other), SLOT, DOFF and DSEC (one after the other),
;            and C0 to C5 (one after the other)
;    cells   for the ways back from its routines: RETURNS (see tools/asm.py)
;    SDPRE   C0 less 40, as a byte: 256 is added if that is below 0
;    SDBUF   514 bytes of RAM at the start of a page: a sector, and its checksum
;    SDNAME  where the wanted file's name is, at the start of a page, with a 0 after it
;    macros  SDGET label   A = the next byte to write, and on to label
;            SDPUT         store SDT as the next byte read
;            SDSTEP        after either: what is left to do, if they did not move on
;            SDPTR         aim both of those: used when a sector is to be read or written
;            SDDPTR        aim both of those at SDBUF: used for a sector of the directory
;            SDFOLDER      C2 = this ROM's folder of the card, as folders.asm has them. MAR is at C2, so an STI
;                          does it. (B8Script's is 0, and C2 is that already: its macro is empty)
;            (a ROM whose bytes always go by way of SDBUF aims them in SDPTR, and leaves
;            SDDPTR empty. One that reads and writes anywhere does it the other way round.)
;    labels  SDNC    no card: nothing answered
;            SDOLD   a card that counts in bytes, which this cannot use
;            SDFAIL  the card answered wrongly, or stopped answering
;            SDNOT   the card is not ours: its first two bytes are not our mark. Nothing here
;                    writes to such a card, and nothing here can make it ours: a card is
;                    formatted once, from a PC or by FORMAT.BAS
;
;  SDKEYS, given to the assembler with --set, puts CALL POLL before every byte. POLL is that ROM's
;  own: it takes what has come from the terminal. A save of 50K takes three seconds, and the UART
;  holds only 16 keys. The editor is the one ROM that asks for it. In all others not a byte is
;  different.
;
;  HOWTO, given in the same way, is for the ROMs that look for their page on the card when they start: start.asm. An empty
;  slot must not cost them 0.7 seconds, so the wait for the answer to command 0 is a short one, 1,024 bytes long or 0.045
;  seconds: a card answers that one within 8 bytes, or never. See SDWAIT0.
;
;  The steps of one bit, from the listing: 36, or 37 where the jump back is a long one. So the
;  clock is 7,372,800 / 36 = 205 kHz at the most, and a card may be started with anything up to
;  400 kHz. One speed does for everything.
; ============================================================

; ---- One byte each way. A = the byte to send. A = the byte that came.
;      CALL SDX/SDRCV sends $FF, which is how a byte is fetched: the card sends, and we
;      keep our line high. CALL SDX/SDOFF lets go of the card first, and so gives it
;      eight clocks that it does nothing with, which a card wants after its last job.
;
;      The byte is in SDS, and goes round through the carry nine times. Each time round
;      the bit that came in goes in at the bottom, and the next bit to send comes out at
;      the top. The first bit in is from before the first clock and means nothing: it
;      falls out again on the ninth time, which has no clock.
;
;      The card takes our bit as the clock rises. It changes its own as the clock falls,
;      and we look just before the next fall: it has had the whole bit to settle.
SDOFF:  LDM SDSEL
        STI #$27        ; (select high, clock low: the clock is put high in the loop)
SDRCV:  LDA #$FF
SDX:    STA SDS
        IF SDKEYS       ; (a ROM that must not lose a key while the card works: see SDKEYS above)
        CALL POLL
        ENDIF
        LDM SDB         ; SDB counts the bits: a 1 that moves left until it falls out
        STI #1
SDX1:   LDA MSR         ; bit 7 is the card's line, upside down,
        ADD A           ;   and now it is in the carry
        LDA SDS
        ADC A           ; in at the bottom, and the top bit out to the carry
        STA SDS
        LDA SDSEL       ; $2F: flow control, select low, clock low, data low.
        SBB #0          ;   A 1 to send takes one off: data high
        STA MCR         ; the clock falls, and our bit is on the line
        AND #$FB
        STA MCR         ; the clock rises: the card takes the bit
        LDA SDB
        ADD A
        STA SDB
        JNC SDX1
        LDA MSR         ; the eighth bit of the card's
        ADD A
        LDA SDS
        ADC A
        XOR #$FF        ; (its line is upside down)
        RET SDX

; ---- Send a command. A = its first byte, and C1 to C5 are the rest: four of argument
;      and one of checksum. A = the card's answer XOR $FF, or 0 if none came.
;      CALL SDCMD/SDWAIT only waits: for the first byte that is not $FF.
;      CALL SDCMD/SDWAIT0, with SDIDLE set, waits for the first byte that is not SDIDLE.
;      A wait is 16,384 bytes long, which is 0.7 seconds. So nothing here can hang.
;
;      Before the command, 40 bytes are fetched and dropped, with the card held or let go
;      as it was left. That does four jobs. It is the 74 clocks and more that a card wants
;      before its first command. It fetches what is left of the last command's answer, when
;      that was longer than a byte. It is the pause between two tries at starting a card.
;      And SDP, which counts them, ends on C0.
SDCMD:  STA C0
        LDM SDP
        STI #SDPRE
SDCMD0: CALL SDX/SDRCV
        INC SDP
        XOR #C0
        JNZ SDCMD0
        LDM SDSEL       ; the card is taken hold of: its select goes low with the
        STI #$2F        ;   command's first clock, and stays low until SDIO lets go
SDCMD1: LML SDP         ; (MAR = the cell SDP points at)
        LDA M+
        CALL SDX
        INC SDP
        XOR #C0+6
        JNZ SDCMD1
SDWAIT: LDM SDIDLE
        STI #$FF
SDWAIT0:
        IF HOWTO
        LDA C0          ; How long, from the command: $40 + $BC is $FC, and that is the short wait for command 0. All
        ADD #$BC        ;   others are $48 and up. With them the sum goes round, to $04 and up, and bit 7 makes $84 of
        OR  #$80        ;   that and up: a wait of 1.4 seconds at the most, and for a sector 1.3
        STA SDTO+1
        ELSE
        LDM SDTO+1      ; (the low half starts as it happens to be: that is 255 bytes
        STI #$C0        ;   of the 16,384 at the most)
        ENDIF
SDW1:   CALL SDX/SDRCV
        XOR SDIDLE
        JNZ SDW2
        INC SDTO
        JNZ SDW1
        INC SDTO+1
        JNZ SDW1
SDW2:   RET SDCMD

; ---- Read or write one sector of this ROM's folder. A = 0 to read and 7 to write. C3 and C4 are its number,
;      and the bytes go where SDPTR aimed them.
SDIO:   STA SDW
        SDPTR
        ADD #$51        ; the command: 17 to read one sector, 24 to write one
        CALL SDCMD
        XOR #$FF
        JNZ SDFAIL      ; its answer must be 0
        LDA SDW
        JZ  SDIO1
        CALL SDX/SDRCV  ; to write: a byte's gap, and then $FE says that the sector follows
        LDA #$FE
        CALL SDX,SDIO2
SDIO1:  CALL SDCMD/SDWAIT       ; to read: the card says $FE when it has found the sector
        XOR #$01
        JNZ SDFAIL
SDIO2:  LDM SDN         ; 514 bytes: the sector, and two of checksum. Nothing looks at the
        STI #$FE        ;   checksum, either way: it is stored after the sector, or the two
        STI #$FD        ;   bytes after the sector are sent for it
SDIO3:  LDA SDW
        JZ  SDIO4
        SDGET SDIO5
SDIO4:  LDA #$FF
SDIO5:  CALL SDX
        STA SDT
        LDA SDW
        JNZ SDIO6
        SDPUT
SDIO6:  SDSTEP
        INC SDN
        JNZ SDIO3
        INC SDN+1
        JNZ SDIO3
        LDA SDW
        JZ  SDIO7
        CALL SDCMD/SDWAIT       ; written: the card says whether it took the sector. Of its
        AND #$1F                ;   byte, 00101 is yes. (It comes here XOR $FF)
        XOR #$1A
        JNZ SDFAIL
        LDM SDIDLE              ; then it holds its line low until the sector is in its
        STI #0                  ;   flash: wait for a byte that is not 0
        CALL SDCMD/SDWAIT0
        JZ  SDFAIL
SDIO7:  CALL SDX/SDOFF
        RET SDIO

; ---- Read sector DSEC of the directory into SDBUF. CALL SDDIO with A = 7 writes it.
SDDRD:  LDA #0          ; (CALL SDDIO/SDDRD)
SDDIO:  STA SDW
        LDM C3
        STI #0
        LDA DSEC
        STA C4
        SDDPTR
        LDA SDW
        CALL SDIO
        RET SDDIO

; ---- On to the next entry of the directory. A = its number, which is 0 when there are
;      no more. DSEC is the sector it is in, which is in SDBUF, and DOFF is where.
SDNXT:  LDA #16         ; 16 entries of 16 bytes in a sector: its second half is not used
        ADDS DOFF
        JNC SDNXT1
        INC DSEC
        CALL SDDIO/SDDRD
SDNXT1: INC SLOT
        RET SDNXT

; ---- Look through the directory, from the entry that SLOT, DSEC and DOFF are at, for the
;      name at SDNAME + SDNB. A = 0: found, and those three say where. A = 1: it is not there.
;      SDNAME has a 0 at its 13th byte, so with SDNB = 12 the name is no name at all, and what
;      is found is the first entry that is free.
SDFND:  LDA DOFF
        STA SDQ         ; SDQ walks the entry, and SDJ the name
        LDA SDNB
        STA SDJ
SDFND1: LML SDQ,#>SDBUF
        LDA M+
        STA SDT
        LML SDJ,#>SDNAME
        XOR M+
        JNZ SDFND2      ; not this one
        LDA SDT
        JZ  SDFND3      ; both ended, and at the same place
        INC SDQ
        INC SDJ
        JMP SDFND1
SDFND2: CALL SDNXT
        JNZ SDFND
        LDA #1
SDFND3: RET SDFND

; ---- Start the card, and see that it is ours. Afterwards the first sector of the
;      folder's directory is in SDBUF, and SLOT, DSEC and DOFF are at its first entry.
;      CALL SDMNT/SDDIR goes back to that first entry, on a card that is started.
SDMNT:
        LDM SDSEL       ; the card is let go: the 40 bytes before the first command are
        STI #$27        ;   its 74 clocks and more, with our line high
        LDM C1          ; 1. Command 0, "go idle". With select low it also means "talk in
        STI #0          ;    this simple way". Its checksum, $95, is looked at: the card
        STI #0          ;    does not know yet that no others will be
        STI #0
        STI #0
        STI #$95
        LDA #$40
        CALL SDCMD
        XOR #$FE
        JNZ SDNC        ; the answer must be 1, "idle". Nothing at all is no answer, and no card
        LDM C3          ; 2. Command 8: "3.3 volts". A card of the first kind does not know
        STI #1          ;    it, and one that does sends four more bytes, which the next
        STI #0          ;    command's 40 fetch. Its checksum, $D5, is looked at too.
        STI #$D5        ;    What the card made of it shows in step 4
        LDA #$48
        CALL SDCMD
        LDM C1          ; 3. Command 55 and then 41, "start, and I can count in sectors",
        STI #$40        ;    again and again until the answer is 0: ready. A card may take
        STI #0          ;    a second: 255 tries are that long
        STI #0
        LDM SDN
        STI #0
SDMNT1: INC SDN
        JZ  SDFAIL
        LDA #$77
        CALL SDCMD
        LDA #$69
        CALL SDCMD
        JZ  SDFAIL      ; (no answer at all: the card has gone)
        XOR #$FF
        JNZ SDMNT1
        LDM C1          ; (the high byte of a sector's number is 0 on every card)
        STI #0
        SDFOLDER        ;    and the next one says which folder, from here on. (Command 58 looks at neither)
        LDA #$7A        ; 4. Command 58: what kind of card? Bit 6 of the next byte says
        CALL SDCMD      ;    that it counts in sectors: SDHC or SDXC, 4 GB and up
        CALL SDX/SDRCV
        AND #$40
        JZ  SDOLD
SDDIR:  LDM SLOT        ; entry 1 is the first: entry 0 is where the mark is
        STI #1
        STI #16
        STI #0          ; (DSEC)
        CALL SDDIO/SDDRD
        LML #0,#>SDBUF  ; Is it ours? The folder's first two bytes say so, and which layout
                        ;   it has: "B" and "1"
        LDA M+
        XOR #'B'
        JNZ SDNOT
        LDA M+
        XOR #'1'
        JNZ SDNOT
        RET SDMNT
