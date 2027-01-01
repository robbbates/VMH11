; ============================================================
;  CP/M 2.2 on a Z80, for VMH11: ROM bank 9.
;
;  This ROM is a Z80. The Z80 itself is in banks/shared/z80.asm, because ROM bank 15, the ZX81, is made
;  from the same text: it reads a Z80 program out of RAM, an instruction at a time, and does what each one says. The top
;  of that file says what holds it up. Here is what makes a CP/M computer of it: the BIOS's calls, the card and
;  the start. docs/cpm.md says how to use it, and docs/z80.md how it works: it follows two instructions from their fetch to the next.
;
;  Nothing interrupts. There are no ports: IN reads $FF.
; ============================================================

; ---- where things are in the Z80's memory. tools/card.py has the same numbers
CCP     = $DE00         ; CP/M's command processor, 2K, and after it the BDOS: both from the card
BIOS    = $F400         ; the BIOS's half in 8080 code, from the card too, and its tables
SYSSECS = 12            ; how many sectors of the card that is: the first 12 of drive A:
SDBUF   = $FB00         ; one sector of the card: 2 pages
SDBUF2  = $FC00         ;   (the second of them)
SCR     = $FD00         ; the page that stores go through
                        ; $FE00: the cells below, and the UART
PTAB    = $FF00         ; for every byte: its sign, its zero flag, 4 if its parity is even

; ---- page $FE: the cells. $00 to $34, $49, $4A and $76 to $85 are z80.asm's. These are ours:
BL      = $35           ; the card: where the next byte of a sector goes. Low byte, then page
BH      = $36
PG      = $37           ; pages of the sector still to do
SDSEL   = $38           ; what MCR is with the clock low: $2F holds the card, $27 lets it go
SDP     = $39           ; which byte of a command is next
SDPN    = $3A           ; where SDP starts: so many bytes are fetched before a command
SDIDLE  = $3B           ; what the card says while there is nothing to say
SDTO    = $3C           ; how long to wait for it: two bytes
SDTO2   = $3D
SDN     = $3E           ; tries at starting a card
C0      = $3F           ; a command to the card: six bytes. C2 to C4 are the sector's number
C1      = $40
C2      = $41
C3      = $42
C4      = $43
C5      = $44
CURV    = $45           ; not 0: SDBUF holds sector C3 C4 of CP/M's part of the card
DIRTY   = $46           ; not 0: and it has been changed since it was read
R_FAIL  = $47           ; where to go if the card fails: whoever asks for the card says first. Page, then low byte
STP     = AA            ; the page at the start: start-disk.asm says what these are. The Z80 has nothing in its A yet
SDFLD   = $88
STQR    = $89
STQP    = $8A
STN     = $8B
SDT     = $8C
STW     = $8D
STQ     = $90           ; (and 40 after it)
SDNAME  = CCP             ; (CP/M comes from the card right after that. SCR will not do: SDRD stores by way of it)
        RETURNS $4B,$75         ; the ways back from the routines. The assembler shares them out

; ---- page $FE: the UART. Always store to it by naming its cell: docs/instruction-set.md says why
RBR     = $F8           ; a character in, or out
DLM     = $F9
FCR     = $FA
LCR     = $FB           ; the line control register. It is 0 after a reset and at no other time
MCR     = $FC           ; flow control, and three pins to the card: data 1, clock 4, select 8
LSR     = $FD           ; bit 0: a character has come. Bit 5: one may be sent
MSR     = $FE           ; bit 7: the card's data line. Every one of these four pins is upside down

; ---- Nothing has to be done now and then in this ROM, and a port reads $FF. z80.asm says what these are for
        MACRO JUMPED
        ENDM
        MACRO JUMPEDM
        ENDM
        MACRO LANDED
        ENDM
        MACRO LANDEDJ
        ENDM
        MACRO LANDEDR
        ENDM
        MACRO BLOCKED
        ENDM
        MACRO PORTBC
        LDA #$FF
        ENDM
        INCLUDE ../../shared/z80.asm

; ============================================================
;  The BIOS's calls. In bios.asm each is one byte, a code that an 8080 has no
;  instruction for. A Z80 has instructions for them all: $10 is DJNZ. So here the calls are $ED $80 to $ED $89,
;  which even a Z80 has nothing for. The card keeps the one byte, which an 8080 could use too: when CP/M has come from the card,
;  this ROM changes the one-byte calls in RAM to its own. See LOADSYS. They are two bytes, so most of them
;  cover the RET after the old one, and end with a RET of their own.
; ============================================================

; ---- $ED $80: is a key waiting? A = $FF if one is, 0 if not.
;      But first, a changed sector goes to the card. A program that asks for the keyboard
;      may be about to wait a long time, and that is when a card is pulled out
;      $ED $88 is the same with no RET, for a program that asks here itself
        PLACE $ED,$80
        CALL WAITING,RETT
        PLACE $ED,$88
        CALL WAITING,NX2
        LOOSE
WAITING:INC RR                  ; (R moves while a person thinks)
        LDA DIRTY
        JZ  CONST1
        STC R_FAIL,#>CONSTF,#<CONSTF
        CALL FLUSH
CONST1: LDA LSR
        AND #1
        JZ  CONST2
        LDA #$FF
CONST2: STA AA
        RET WAITING
        LOOSE
CONSTF: CALL LOST
        JMP CONST1

; ---- $ED $81: wait for a key. A = the key, seven bits of it, as CP/M wants it.
;      $ED $86: all eight. (A program that wants files from the line, as XM does, asks here itself)
        PLACE $ED,$81
        CALL GETKEY,CONIN7
        LOOSE
CONIN7: AND #$7F
        STA AA
        NEXT 2
        PLACE $ED,$86
        CALL GETKEY,CONIN8
        LOOSE
CONIN8: STA AA
        NEXT 2
        LOOSE
GETKEY: LDA DIRTY
        JZ  KEYWAIT
        STC R_FAIL,#>CONINF,#<CONINF
        CALL FLUSH
KEYWAIT:
        STTYPED KEYGOT          ; (a number on the page at the start types)
        INC RR
        LDA LSR
        AND #1
        JZ  KEYWAIT
        LDA RBR
        STFIRST                 ; (only the very first key after power-on or reset is looked at)
KEYGOT: RET GETKEY
        LOOSE
CONINF: CALL LOST
        JMP KEYWAIT

; ---- $ED $82: send the character in C
        PLACE $ED,$82
CONOUT: LDA LSR
        AND #$20
        JZ  CONOUT
        LDA CC
        STA RBR
        JMP RETT

; ---- $ED $89: the same with no RET, for a program that asks here itself
        PLACE $ED,$89
PUTCH:  LDA LSR
        AND #$20
        JZ  PUTCH
        LDA CC
        STA RBR
        NEXT 2

; ---- $ED $87: the same, and INC HL. The BIOS's greeting has the one-byte call and that INX H side by side
        PLACE $ED,$87
GREET:  LDA LSR
        AND #$20
        JZ  GREET
        LDA CC
        STA RBR
        INC LL
        JNZ GREET1
        INC HH
GREET1: NEXT 2

; ---- $ED $83 and $ED $84: a record of 128 bytes, from or to the sector that is in SDBUF.
;      The BIOS's 8080 half has worked out, and left in the Z80's registers:
;        H and L   which sector, counted from the first of CP/M's
;        D and E   where in memory the record is
;        B         which half of the sector, 0 or 1, and A which quarter of that: 0 or $80
;      A = 0 afterwards, or 1 if the card failed: then CP/M says "Bad Sector".
;
;      D and E walk the record, and are put back. TL walks the quarter of the sector: its low seven bits
;      are 0 again after 128 bytes. A half is one page, so each half has a loop with its page in it
        MACRO GIVE              ; a byte from page \1 to the record. \2 is the next line
        PLANT DD,EE
        LML TL,#>\1
        LDA M+
        ATPLANT EE
        STA M+
        INC EE
        JNZ \2
        INC DD
        ENDM
        MACRO MORE              ; and round again
        INC TL
        AND #$7F
        JNZ \1
        ENDM
        PLACE $ED,$83           ; read a record
        STC R_FAIL,#>RWFAIL,#<RWFAIL
        CALL GETSEC
        LDA DD
        STA VV
        LDA AA
        STA TL
        LDA BB
        AND #1
        JNZ READB
READA:  GIVE SDBUF,READA1
READA1: MORE READA
        JMP COPIED
        LOOSE
READB:  GIVE SDBUF2,READB1
READB1: MORE READB
        JMP COPIED
        LOOSE
COPIED: LDA VV
        STA DD
        LDA #$80                ; (128 and 128 more is a page: E as it was)
        ADDS EE
DONE:   LDA #0
        STA AA
        JMP RETT
        LOOSE
RWFAIL: LDA #1
        STA AA
        JMP RETT

;      A record that is written goes to the card at once if C is 1, which is how CP/M marks the
;      directory. If not, it waits in SDBUF: three more records of the same sector are likely
;      to follow. It goes when another sector is wanted, when the keyboard is asked for
;      anything, and at a warm start
        MACRO GET               ; a byte from the record to page \1. \2 is the next line
        LDA EE+
        LMPA
        LML TL,#>\1
        STA M+
        INC EE
        JNZ \2
        INC DD
        ENDM
        PLACE $ED,$84           ; write a record
        STC R_FAIL,#>RWFAIL,#<RWFAIL
        CALL GETSEC
        STC DIRTY,#1
        LDA DD
        STA VV
        LDA AA
        STA TL
        LDA BB
        AND #1
        JNZ WRITEB
WRITEA: GET SDBUF,WRITEA1
WRITEA1:
        MORE WRITEA
        JMP WRITTEN
        LOOSE
WRITEB: GET SDBUF2,WRITEB1
WRITEB1:
        MORE WRITEB
        JMP WRITTEN
        LOOSE
WRITTEN:
        LDA CC
        XOR #1
        JNZ COPIED
        LDA VV                  ; (D and E are put back first, for FLUSH may not come back)
        STA DD
        LDA #$80
        ADDS EE
        CALL FLUSH
        JMP DONE

; ---- $ED $85: a warm start. A program may have used the CCP's memory, so CP/M is read from the
;      card again. The card is started again too: it may be another card.
;      This call covers the LXI SP,100H before the old one, so it does that as well
        PLACE $ED,$85
        STC R_FAIL,#>WARMF,#<WARMF
        CALL FLUSH
WARM1:  CALL LOADSYS
        STC SPL,#<$100,#>$100
        NEXT 4
        LOOSE
WARMF:  CALL LOST
        JMP WARM1

; ---- make the sector in B, H and L the one in SDBUF
        LOOSE
GETSEC: LDA CURV
        JZ  GETSEC1
        LDA BB                  ; the sector's number has three bytes. The high one is $08 and up: CP/M's part of the card starts at
        SHR A                   ;   sector 524,288, and B says which 65,536 of it, above the bit that says which half of the sector
        AND #$7F
        ADD #8
        XOR C2
        JNZ GETSEC1
        LDA HH
        XOR C3
        JNZ GETSEC1
        LDA LL
        XOR C4
        JZ  GETSEC2             ; it is there already
GETSEC1:
        CALL FLUSH
        STC CURV,#0
        LDA BB
        SHR A
        AND #$7F
        ADD #8
        STA C2
        LDA HH
        STA C3
        LDA LL
        STA C4
        STC BH,#>SDBUF
        CALL SDRD
        STC CURV,#1
GETSEC2:
        RET GETSEC

; ---- if SDBUF was changed, write it to the card
        LOOSE
FLUSH:  LDA DIRTY
        JZ  FLUSH1
        STC DIRTY,#0
        STC BH,#>SDBUF
        CALL SDWR
FLUSH1: RET FLUSH

; ---- A changed sector could not be written. The program was told long ago that its record
;      was written, so the only one left to tell is the person. Then things go on: if the
;      card is still wrong, the next read or write says "Bad Sector"
        LOOSE
LOST:   AT  SDBUF               ; (the text is stored in SDBUF, which holds nothing now)
        TEXT "\r\nNot written\r\n\0"
        CALL SAY
        RET LOST

; ---- send the text in SDBUF, up to its 0
        LOOSE
SAY:    STC BL,#0
SAY1:   LML BL,#>SDBUF
        LDA M+
        JZ  SAY3
        STA VV
SAY2:   LDA LSR
        AND #$20
        JZ  SAY2
        LDA VV
        STA RBR
        INC BL
        JMP SAY1
        LOOSE
SAY3:   RET SAY

; ============================================================
;  The SD card. It is sd.asm's way of doing it, without our own directory, and with a
;  second, faster loop for reading a sector. docs/sd-card.md walks through what goes over the
;  wires. MCR also holds flow control, $22, and every byte stored there has it.
; ============================================================

; ---- One byte each way. A = the byte to send. A = the byte that came.
;      CALL SDX/SDRCV sends $FF, which is how a byte is fetched. CALL SDX/SDOFF lets go of
;      the card first, and so gives it eight clocks that it does nothing with.
;
;      The byte is in SDS, and goes round through the carry nine times. Each time round the
;      bit that came in goes in at the bottom, and the next bit to send comes out at the
;      top. The first time nothing has come yet, so a 0 goes in: it falls out again on the
;      ninth time, which has no clock. The eight with a clock are written out one after
;      another: 23 steps a bit, which is 321 kHz, and a card may be started with anything up
;      to 400.
;
;      The card takes our bit as the clock rises. It changes its own as the clock falls,
;      and we look just before the next fall: it has had the whole bit to settle.
        MACRO BITOUT            ; the carry goes to the card
        LDA SDSEL               ; $2F: flow control, select low, clock low, data low.
        SBB #0                  ;   A 1 to send takes one off: data high
        STA MCR                 ; the clock falls, and our bit is on the line
        AND #$FB
        STA MCR                 ; the clock rises: the card takes the bit
        ENDM
        MACRO BITIO
        LDA MSR                 ; bit 7 is the card's line, upside down,
        ADD A                   ;   and now it is in the carry
        LDA SDS
        ADCS SDS                ; in at the bottom, and the top bit out to the carry
        BITOUT
        ENDM
        MACRO BIT8              ; the eighth bit of the card's. A = the byte
        LDA MSR
        ADD A
        LDA SDS
        ADC A
        XOR #$FF                ; (its line is upside down)
        ENDM
        LOOSE
SDOFF:  STC SDSEL,#$27
SDRCV:  LDA #$FF
SDX:    STA SDS
        ADDS SDS                ; twice the byte: its top bit is in the carry
        BITOUT
        BITIO
        BITIO
        BITIO
        BITIO
        BITIO
        BITIO
        BITIO
        BIT8
        RET SDX

; ---- Send a command. A = its first byte, and C1 to C5 are the rest. A = the card's answer
;      XOR $FF, or 0 if none came. First some bytes are fetched and dropped: 80 before a
;      card is started, and 4 after that. It wants 74 clocks at least. The rest is for time: see SDINIT, 3.
;      CALL SDCMD/SDWAIT only waits: for the first byte that is not $FF.
;      CALL SDCMD/SDWAIT0, with SDIDLE set, waits for the first byte that is not SDIDLE.
;      A wait is 20,480 bytes long at the most, which is 0.6 seconds: so nothing here can hang. (A big
;      card may be busy for half a second after a sector is written. A faster bit needs a longer count)
        LOOSE
SDCMD:  STA C0
        LDA SDPN
        STA SDP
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
        STC SDTO2,#$B0          ; (up to 0, and 256 bytes for each)
SDW1:   CALL SDX/SDRCV
        XOR SDIDLE
        JNZ SDW2
        INC SDTO
        JNZ SDW1
        INC SDTO2
        JNZ SDW1
SDW2:   RET SDCMD

; ---- Start the card: sd.asm's four steps
        LOOSE
SDINIT: STC SDSEL,#$27          ; the card is let go
        STC SDPN,#C0+176        ; (80 before C0, as a byte)
        LDM C1                  ; 1. Command 0, "go idle". Its checksum is looked at
        STI #0
        STI #0
        STI #0
        STI #0
        STI #$95
        LDA #$40
        CALL SDCMD
        XOR #$FE
        JNZ SDERR               ; the answer must be 1, "idle". No answer is no card
        LDM C3                  ; 2. Command 8: "3.3 volts"
        STI #1
        STI #0
        STI #$D5
        LDA #$48
        CALL SDCMD
        STC C1,#$40             ; 3. Command 55 and then 41, "start, and I can count in sectors",
        STC C3,#0               ;    until the answer is 0: ready. A card may take a second. 255 tries
                                ;    are 1.3, of which the 80 bytes before each command are the most
        STC SDN,#0
SDINIT1:
        INC SDN
        JZ  SDERR
        LDA #$77
        CALL SDCMD
        LDA #$69
        CALL SDCMD
        JZ  SDERR               ; (no answer at all: the card has gone)
        XOR #$FF
        JNZ SDINIT1
        STC C1,#0
        LDA #$7A                ; 4. Command 58: what kind of card? Bit 6 of the next byte says
        CALL SDCMD              ;    that it counts in sectors: SDHC or SDXC
        CALL SDX/SDRCV
        AND #$40
        JZ  SDERR
        STC SDPN,#C0-4
        RET SDINIT

; ---- Read sector C2 C3 C4 into the two pages from BH.
;      Here a byte from the card is written out, eight bits in a row, with nothing to send:
;      20 steps a bit, which is 369 kHz. A started card takes 25 MHz
        MACRO CLOCK
        LDA #$2E                ; the clock falls,
        STA MCR
        LDA #$2A                ;   and rises
        STA MCR
        ENDM
        MACRO BITIN
        LDA MSR
        ADD A
        LDA SDS
        ADCS SDS
        CLOCK
        ENDM
        LOOSE
SDRD:   LDA #$51                ; command 17
        CALL SDCMD
        XOR #$FF
        JNZ SDERR               ; its answer must be 0
        CALL SDCMD/SDWAIT       ; the card says $FE when it has found the sector
        XOR #$01
        JNZ SDERR
        STC BL,#0
        STC PG,#2
SDRD1:  PLANT BH,BL             ; get ready to store at BL, BH
        CLOCK
        BITIN
        BITIN
        BITIN
        BITIN
        BITIN
        BITIN
        BITIN
        BIT8
        ATPLANT BL
        STA M+
        INC BL
        JNZ SDRD1
        INC BH
        DEC PG
        JNZ SDRD1
        CALL SDX/SDRCV          ; two bytes of checksum, which nothing looks at
        CALL SDX/SDRCV
        CALL SDX/SDOFF
        RET SDRD

; ---- Write the two pages from BH to sector C2 C3 C4
        LOOSE
SDWR:   LDA #$58                ; command 24
        CALL SDCMD
        XOR #$FF
        JNZ SDERR
        CALL SDX/SDRCV          ; a byte's gap, and then $FE says that the sector follows
        LDA #$FE
        CALL SDX
        STC BL,#0
        STC PG,#2
SDWR1:  LDA BH
        LML BL
        LMH A
        LDA M+
        CALL SDX
        INC BL
        JNZ SDWR1
        INC BH
        DEC PG
        JNZ SDWR1
        CALL SDX/SDRCV          ; two bytes for a checksum
        CALL SDX/SDRCV
        CALL SDCMD/SDWAIT       ; the card says whether it took the sector. Of its byte,
        AND #$1F                ;   00101 is yes. (It comes here XOR $FF)
        XOR #$1A
        JNZ SDERR
        STC SDIDLE,#0           ; then it holds its line low until the sector is in its flash
        CALL SDCMD/SDWAIT0
        JZ  SDERR
        CALL SDX/SDOFF
        RET SDWR

; ---- The card failed. Let go of it, forget what is in SDBUF, and go where whoever asked for
;      the card said to
        LOOSE
SDERR:  CALL SDX/SDOFF
        STC CURV,#0
        STC DIRTY,#0
        RET FAIL

; ============================================================
;  Starting
; ============================================================

; ---- Power-on and reset: the UART, as in the other two ROMs
        LOOSE
COLD:   LDA #$83                ; 115,200 baud, 8 bits, no parity
        STA LCR
        STA FCR                 ; FIFOs on, and flow control at 8 characters
        LDA #4                  ; (7,372,800 Hz / 16 / 4 = 115,200)
        STA RBR
        LDA #0
        STA DLM
        LDA #3
        STA LCR                 ; (and now it is not 0: see NOP)
        LDA #$22                ; flow control on: with 8 characters waiting, the UART tells
        STA MCR                 ;   the terminal to stop
        STC SDFLD,#$18,#0       ; LOADSYS is to show the line "how this works"
AGAIN1:
        INCLUDE ../../shared/clean.asm  ; a clean screen
        INCLUDE ../../shared/z80-start.asm
        STC DIRTY,#0
        CALL LOADSYS
        STC PCL,#<BIOS,#>BIOS   ; and the BIOS's first jump is its cold start
        JMP GO

; ---- Start the card, and read CP/M to where it runs: SYSSECS sectors, from the first of
;      CP/M's part of the card, which is sector 524,288.
;      Then the BIOS's calls are changed to this ROM's. The BIOS starts with a row of jumps, so each call can be found
;      there: \1 is which jump. After ATCALL, WAS looks for the code that has to be there, and NOW puts the new one in its place, after $ED.
;      If there is another code, it is not a BIOS that this ROM knows
        MACRO ATCALL            ; get ready to point MAR at where that jump goes to, and \2 on
        AT  BIOS+1+\1+\1+\1
        LDA M+
        ADD #\2
        ENDM
        MACRO WAS
        LMPA
        XOR #\1
        JNZ NOCARD
        ENDM
        MACRO NOW
        LMP
        STI #$ED
        STI #\1
        ENDM
        LOOSE
LOADSYS:
        STC R_FAIL,#>NOCARD,#<NOCARD
        CALL SDINIT
        CALL STPAGE             ; how this works, if the card has the text. Only after power-on and reset
        LDM C2
        STI #8
        STI #0
        STI #0
        STC BH,#>CCP
LOADSYS1:
        CALL SDRD
        INC C4
        XOR #SYSSECS
        JNZ LOADSYS1
        AT  CCP
        LDA M+
        XOR #$C3
        JNZ NOCARD              ; CP/M starts with a jump. If this is not one, the card has no CP/M
        ATCALL 0,12             ; the greeting, a character of it
        WAS $18
        ATCALL 0,12
        NOW $87
        ATCALL 1,0              ; a warm start
        WAS $31
        ATCALL 1,0
        NOW $85
        ATCALL 2,0              ; is a key waiting?
        WAS $08
        ATCALL 2,0
        NOW $80
        ATCALL 3,0              ; a key
        WAS $10
        ATCALL 3,0
        NOW $81
        ATCALL 4,0              ; a character out
        WAS $18
        ATCALL 4,0
        NOW $82
        ATCALL 13,3             ; a record from the card
        WAS $20
        ATCALL 13,3
        NOW $83
        ATCALL 14,3             ;   and to it. (These two come after a CALL)
        WAS $28
        ATCALL 14,3
        NOW $84
        STC CURV,#0
        RET LOADSYS

; ---- The page at the start, with its text, CPM.TXT
        MACRO STNAME
        AT  SDNAME
        TEXT "CPM.TXT\0"
        ENDM
        MACRO STREAD
        STC BH,#>SDBUF
        CALL SDRD
        ENDM
        INCLUDE ../../shared/start-disk.asm

; ---- No card, or not one with CP/M: say so, wait for a key, and try again
        LOOSE
NOCARD: AT  SDBUF
        TEXT "Card?\r\n\0"
        CALL SAY
BOOTKEY:
        LDA LSR
        AND #1
        JZ  BOOTKEY
        LDA RBR
        JMP LOADSYS
