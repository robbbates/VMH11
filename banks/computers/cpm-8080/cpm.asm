; ============================================================
;  CP/M 2.2 for VMH11: ROM bank 8.
;
;  This ROM is an 8080. It reads an 8080 program out of RAM, an instruction at a time, and does
;  what each one says. Under it is the part of a CP/M BIOS that 8080 code cannot do: a key, a
;  character, and a record of a file to or from the SD card. CP/M itself is not here. The CCP
;  and the BDOS are Digital Research's own, and come from the card at power-on with the rest
;  of the BIOS, which is 8080 code (bios.asm). docs/cpm.md says how to use it all, and
;  follows one instruction from its fetch to the next.
;
;  The machine's instructions are on docs/cheat-sheet.md. What is good to have in mind here:
;     LDA r+     fetch a register, and leave MAR on the cell after it
;     LMP        MAR's high half = the byte at MAR, and its low half = A. So LDA PCL+ and LMP point
;                MAR at the address in PCL and PCH
;     INC r      the register is one more, and so is A. MAR is on the cell after it, as LMP wants
;     DISP       jump to the place that the RAM byte at MAR names, and move MAR on. DISP JNC
;                does it only if the carry is off
;  and of the assembler's own words:
;     PLACE $41  the piece from here to its first jump away stands at the place that DISP reaches by
;                the byte $41
;     LOOSE      the piece from here to its first jump away may stand anywhere
;  A word in capitals that is none of these is a macro: they are just below. The name of a line that
;  is given to a macro, as in PULL CC,POPB1, is where it goes on: most often the next line.
;
;  THREE THINGS HOLD IT UP.
;
;  1. The 8080's memory is the machine's RAM, address for address. The 8080's PC is two cells,
;     and MAR is pointed where they say. CP/M uses page 0 to its last byte, which is why the
;     cells and the UART are in page $FE. This ROM's own RAM is from $FB00 up, and CP/M's
;     BIOS is just below that: so no program looks there.
;
;  2. An 8080 instruction's code is its handler's address. DISP takes the byte that MAR
;     points at and jumps to page (byte AND 31), low byte (byte): code $7E is done at $1E7E.
;     So there is no table to look in, and MAR is left on the byte after the code: a number
;     that follows it is just LDA M+. The price is that the ROM is 256 places, 32 bytes
;     apart, and every one belongs to a code. What a code needs beyond its 32 bytes goes on
;     somewhere else after a jump, and so does everything that is not an instruction: the
;     BIOS and the card are in whatever the instructions leave. The assembler does that
;     cutting and placing (tools/asm.py, PLACE and LOOSE), so this source is in an order
;     for reading and the listing says where each line went.
;
;  3. A byte is stored through a page of RAM. To fetch from the address in H and L is easy: LDA LL+
;     and LMP point MAR there. But LMP wants L in A, and to store, A has to hold the byte. MAR's
;     low half can come from a register instead. Its high half can only come from A, from the
;     ROM, or from the RAM byte MAR points at. So H is first put in the page SCR, at the place
;     that L names (the macro PLANT). Then, with the byte in A: MAR's low half = L, its high half =
;     SCR's page, its high half = the byte there, and MAR is H and L (the macro ATPLANT).
;
;  THE FLAGS are not kept as a byte. Nearly a third of all instructions set them, and few are ever
;  looked at. So an instruction only notes down what they can be told from:
;     ZR     the answer. It is 0 if the zero flag is on, its top bit is the sign flag, and its
;            parity is the parity flag. PTAB, a page that start-up fills, has that for every byte
;     CF     the carry, $FF or 0
;     MK     what was done: an add, a subtract, one more ...
;     HX     and with which number. The half carry can be worked out from these three, and only DAA
;            and PUSH PSW ever ask for it: see HALF
;
;  AFTER EVERY INSTRUCTION comes the same thing, the macro NEXT1 or NEXT: add the instruction's
;  length to PC, point MAR there, and DISP. It is 9 steps, or 11 for an instruction of 2 or 3 bytes,
;  and every handler ends with its own copy.
;
;  The 8080 has 12 codes with no instruction. Six are the BIOS's calls to this ROM: $08,
;  $10, $18, $20, $28 and $30. The rest do what an 8080 does with them.
; ============================================================

; ---- where things are in the 8080's memory. tools/card.py has the same numbers
CCP     = $DE00         ; CP/M's command processor, 2K, and after it the BDOS: both from the card
BIOS    = $F400         ; the BIOS's half in 8080 code, from the card too, and its tables
SYSSECS = 12            ; how many sectors of the card that is: the first 12 of drive A:
SDBUF   = $FB00         ; one sector of the card: 2 pages
SDBUF2  = $FC00         ;   (the second of them)
SCR     = $FD00         ; the page that stores go through
                        ; $FE00: the cells below, and the UART
PTAB    = $FF00         ; for every byte: its sign, its zero flag, 4 if its parity is even, and 2

; ---- page $FE: the 16 registers, all of them the 8080's own. The low half of a pair comes first,
;      so that LDA low+ and LMP point MAR at the address in the pair
CC      = $00           ; B and C, D and E, H and L. H is among the first eight for the sake of DAD:
BB      = $01           ;   ADCS HH
EE      = $02
DD      = $03
LL      = $04
HH      = $05
CF      = $06           ; the carry flag: 0 or $FF
TL      = $07           ; a byte to hand: between two instructions nobody needs it
SDS     = TL            ;   and to the card it is the byte on its way there or back
PCL     = $08           ; PC. The low half of a pointer is best among the last eight: LML PCL
PCH     = $09
SPL     = $0A           ; SP
SPH     = $0B
AA      = $0C           ; A, and the flags but for the carry. These four stay together, in this order
HX      = $0D           ; the number that was added, taken away or compared,
ZR      = $0E           ; the answer,
MK      = $0F           ; and what was done: one of these
K_ADD   = $80           ;   HX was added
K_ADC   = $C0           ;   HX and a carry were
K_SUB   = $CF           ;   HX was taken away, or compared
K_SBB   = $8F           ;   HX and a carry were
K_INR   = $21           ;   one more
K_DCR   = $2F           ;   one less
K_OFF   = $20           ;   something that leaves the half carry off,
K_ON    = $30           ;   or on
K_ODD   = 0             ;   POP PSW found flags that no sum gives: see there. They are in HX

; ---- page $FE: cells
VV      = $10           ; a byte to hand
WL      = $11           ; and another
BL      = $12           ; the card: where the next byte of a sector goes. Low byte, then page
BH      = $13
PG      = $14           ; pages of the sector still to do
SDSEL   = $15           ; what MCR is with the clock low: $2F holds the card, $27 lets it go
SDP     = $16           ; which byte of a command is next
SDPN    = $17           ; where SDP starts: so many bytes are fetched before a command
SDIDLE  = $18           ; what the card says while there is nothing to say
SDTO    = $19           ; how long to wait for it: two bytes
SDTO2   = $1A
SDN     = $1B           ; tries at starting a card
C0      = $1C           ; a command to the card: six bytes. C2 to C4 are the sector's number
C1      = $1D
C2      = $1E
C3      = $1F
C4      = $20
C5      = $21
CURV    = $22           ; not 0: SDBUF holds sector C3 C4 of CP/M's part of the card
DIRTY   = $23           ; not 0: and it has been changed since it was read
R_FAIL  = $24           ; where to go if the card fails: whoever asks for the card says first. Page, then low byte
        RETURNS $26,$34         ; the ways back from the routines. The assembler shares them out

; ---- page $FE: the UART. Always store to it by naming its cell: docs/instruction-set.md says why
RBR     = $F8           ; a character in, or out
DLM     = $F9
FCR     = $FA
LCR     = $FB           ; the line control register. It is 0 after a reset and at no other time
MCR     = $FC           ; flow control, and three pins to the card: data 1, clock 4, select 8
LSR     = $FD           ; bit 0: a character has come. Bit 5: one may be sent
MSR     = $FE           ; bit 7: the card's data line. Every one of these four pins is upside down

; ============================================================
;  Macros
; ============================================================

; ---- The next instruction, after one of one byte. 9 steps.
;      A is PCL after INC, and MAR is on PCH: so LMP points MAR at PC. If A is 0, PC has gone
;      into the next page and PCH is behind. Then DISP does nothing, and the line after
;      it puts that right: so the test costs no steps.
        MACRO NEXT1
        INC PCL
        LMP
        DISP JNZ                ; the code there is the place its handler is at. Go there
        JMP NEXTC
        ENDM

; ---- The same after an instruction of \1 bytes, 2 or 3. 11 steps. Here the carry says it
        MACRO NEXT
        LDA #\1
        ADDS PCL
        LMP
        DISP JNC
        JMP NEXTC
        ENDM

; ---- MAR = the address in a pair of registers. \1 is the pair's low one. A is left as that
        MACRO ATPAIR
        LDA \1+
        LMP
        ENDM

; ---- Get ready to store at the address in a pair: its high byte, \1, goes into the page SCR, at
;      the place that its low byte, \2, names
        MACRO PLANT
        LDA \1
        LML \2,#>SCR
        STA M+
        ENDM

; ---- MAR = the address that was got ready. \1 is the cell with its low byte. A is left alone
        MACRO ATPLANT
        LML \1,#>SCR
        LMH M+                  ; MAR's high half = the byte that was planted
        ENDM

; ---- MAR = the code that is being done
        MACRO ATCODE
        LDA PCL+
        LMP
        ENDM

; ---- SP = SP - 2. Adding $FE leaves the carry on unless it borrowed. \1 is the next line
        MACRO SPDOWN
        LDA #$FE
        ADDS SPL
        JC  \1
        DEC SPH
        ENDM

; ---- Take a byte off the stack, to \1. It starts with SPL in A and MAR on SPH, and leaves them
;      so. \2 is the next line
        MACRO PULL
        LMP
        LDA M+
        STA \1
        INC SPL
        JNZ \2
        INC SPH                 ; one time in 256
        LDA SPL+
        ENDM

; ---- For a jump or a call. The address after the code has its low byte first: that goes to TL
        MACRO LOWBYTE
        LDA M+
        STA TL
        ENDM

; ---- And then PC = that address: the high byte is fetched now. MAR = PC too, so only DISP
;      is left to do. (Where it is written DISP JMP it is the same DISP, "always". But the assembler takes
;      DISP alone for the end of a piece, and there the piece has more to it)
        MACRO TAKE
        ATCODE
        INM
        INM
        LDA M+
        STA PCH
        LDA TL
        STA PCL+                ; (MAR is on PCH)
        LMP
        ENDM

; ---- The sign flag: A's top bit. In A is the answer, whose sign it is, unless POP PSW found odd
;      flags: then it is in HX. The answer is 0 then, and MK is K_ODD.
;      \1 is where to go if the answer is a plain 0: plus, and even. \2 is the next line
        MACRO SIGN
        LDA ZR+
        JNZ \2
        LDA M+                  ; MK
        JNZ \1
        LDA HX
        ENDM

; ---- The parity flag: A = 4 if it is on (even), 0 if not. PTAB has it for every byte. For odd
;      flags EVEN1 makes a byte with that parity. EVEN1's \1 and \2 are as SIGN's, and EVEN2
;      is the next line
        MACRO EVEN1
        LDA ZR+
        JNZ \2
        LDA M+
        JNZ \1
        LDA HX
        AND #4
        XOR #4
        ENDM
        MACRO EVEN2
        LML A,#>PTAB
        LDA M+
        AND #4
        ENDM

; ============================================================
;  The 8080's instructions, by kind. Each is at the place of its own code.
; ============================================================

; ---- NOP, and where it all starts. A reset starts the ROM at 0, which is the place of code 0.
;      So this handler looks first. The UART's line control register is 0 after a reset and
;      never again.
        PLACE $00               ; NOP
        LDA LCR
        JZ  COLD
        NEXT1
        PLACE $FF               ; RST 7
        LDA #$38
        STA TL
        JMP RSTGO

; ---- MOV r,r: one register to another. 4 steps, and the 9 of NEXT1
        MACRO MOV
        LDA \2
        STA \1
        NEXT1
        ENDM
        PLACE $40               ; MOV B,B: nothing to do
        NEXT1
        PLACE $41               ; MOV B,C
        MOV BB,CC
        PLACE $42               ; MOV B,D
        MOV BB,DD
        PLACE $43               ; MOV B,E
        MOV BB,EE
        PLACE $44               ; MOV B,H
        MOV BB,HH
        PLACE $45               ; MOV B,L
        MOV BB,LL
        PLACE $47               ; MOV B,A
        MOV BB,AA
        PLACE $48               ; MOV C,B
        MOV CC,BB
        PLACE $49               ; MOV C,C: nothing to do
        NEXT1
        PLACE $4A               ; MOV C,D
        MOV CC,DD
        PLACE $4B               ; MOV C,E
        MOV CC,EE
        PLACE $4C               ; MOV C,H
        MOV CC,HH
        PLACE $4D               ; MOV C,L
        MOV CC,LL
        PLACE $4F               ; MOV C,A
        MOV CC,AA
        PLACE $50               ; MOV D,B
        MOV DD,BB
        PLACE $51               ; MOV D,C
        MOV DD,CC
        PLACE $52               ; MOV D,D: nothing to do
        NEXT1
        PLACE $53               ; MOV D,E
        MOV DD,EE
        PLACE $54               ; MOV D,H
        MOV DD,HH
        PLACE $55               ; MOV D,L
        MOV DD,LL
        PLACE $57               ; MOV D,A
        MOV DD,AA
        PLACE $58               ; MOV E,B
        MOV EE,BB
        PLACE $59               ; MOV E,C
        MOV EE,CC
        PLACE $5A               ; MOV E,D
        MOV EE,DD
        PLACE $5B               ; MOV E,E: nothing to do
        NEXT1
        PLACE $5C               ; MOV E,H
        MOV EE,HH
        PLACE $5D               ; MOV E,L
        MOV EE,LL
        PLACE $5F               ; MOV E,A
        MOV EE,AA
        PLACE $60               ; MOV H,B
        MOV HH,BB
        PLACE $61               ; MOV H,C
        MOV HH,CC
        PLACE $62               ; MOV H,D
        MOV HH,DD
        PLACE $63               ; MOV H,E
        MOV HH,EE
        PLACE $64               ; MOV H,H: nothing to do
        NEXT1
        PLACE $65               ; MOV H,L
        MOV HH,LL
        PLACE $67               ; MOV H,A
        MOV HH,AA
        PLACE $68               ; MOV L,B
        MOV LL,BB
        PLACE $69               ; MOV L,C
        MOV LL,CC
        PLACE $6A               ; MOV L,D
        MOV LL,DD
        PLACE $6B               ; MOV L,E
        MOV LL,EE
        PLACE $6C               ; MOV L,H
        MOV LL,HH
        PLACE $6D               ; MOV L,L: nothing to do
        NEXT1
        PLACE $6F               ; MOV L,A
        MOV LL,AA
        PLACE $78               ; MOV A,B
        MOV AA,BB
        PLACE $79               ; MOV A,C
        MOV AA,CC
        PLACE $7A               ; MOV A,D
        MOV AA,DD
        PLACE $7B               ; MOV A,E
        MOV AA,EE
        PLACE $7C               ; MOV A,H
        MOV AA,HH
        PLACE $7D               ; MOV A,L
        MOV AA,LL
        PLACE $7F               ; MOV A,A: nothing to do
        NEXT1

; ---- MOV r,M: the byte at the address in H and L, to a register
        MACRO MOVFROM
        ATPAIR LL
        LDA M+
        STA \1
        NEXT1
        ENDM
        PLACE $46               ; MOV B,M
        MOVFROM BB
        PLACE $4E               ; MOV C,M
        MOVFROM CC
        PLACE $56               ; MOV D,M
        MOVFROM DD
        PLACE $5E               ; MOV E,M
        MOVFROM EE
        PLACE $66               ; MOV H,M
        MOVFROM HH
        PLACE $6E               ; MOV L,M
        MOVFROM LL
        PLACE $7E               ; MOV A,M
        MOVFROM AA

; ---- MOV M,r: a register to the address in H and L. See idea 3 at the top
        MACRO MOVTO
        PLANT HH,LL
        LDA \1
        ATPLANT LL
        STA M+
        NEXT1
        ENDM
        PLACE $70               ; MOV M,B
        MOVTO BB
        PLACE $71               ; MOV M,C
        MOVTO CC
        PLACE $72               ; MOV M,D
        MOVTO DD
        PLACE $73               ; MOV M,E
        MOVTO EE
        PLACE $74               ; MOV M,H
        MOVTO HH
        PLACE $75               ; MOV M,L
        MOVTO LL
        PLACE $77               ; MOV M,A
        MOVTO AA

; ---- MVI: the byte after the code, to a register or to the address in H and L
        MACRO MVI
        LDA M+
        STA \1
        NEXT 2
        ENDM
        PLACE $06               ; MVI B,n
        MVI BB
        PLACE $0E               ; MVI C,n
        MVI CC
        PLACE $16               ; MVI D,n
        MVI DD
        PLACE $1E               ; MVI E,n
        MVI EE
        PLACE $26               ; MVI H,n
        MVI HH
        PLACE $2E               ; MVI L,n
        MVI LL
        PLACE $3E               ; MVI A,n
        MVI AA
        PLACE $36               ; MVI M,n
        LDA M+
        STA TL
        PLANT HH,LL
        LDA TL
        ATPLANT LL
        STA M+
        NEXT 2

; ---- LXI: the two bytes after the code, to a pair. The low byte comes first. Storing it
;      moves MAR, so MAR is pointed again for the high byte
        MACRO LXI
        LDA M+
        STA \2
        ATCODE
        INM
        INM
        LDA M+
        STA \1
        NEXT 3
        ENDM
        PLACE $01               ; LXI B,nn
        LXI BB,CC
        PLACE $11               ; LXI D,nn
        LXI DD,EE
        PLACE $21               ; LXI H,nn
        LXI HH,LL
        PLACE $31               ; LXI SP,nn
        LXI SPH,SPL

; ---- LDAX and STAX: A from, or to, the address in B and C or in D and E
        PLACE $0A               ; LDAX B
        ATPAIR CC
        LDA M+
        STA AA
        NEXT1
        PLACE $1A               ; LDAX D
        ATPAIR EE
        LDA M+
        STA AA
        NEXT1
        PLACE $02               ; STAX B
        PLANT BB,CC
        LDA AA
        ATPLANT CC
        STA M+
        NEXT1
        PLACE $12               ; STAX D
        PLANT DD,EE
        LDA AA
        ATPLANT EE
        STA M+
        NEXT1

; ---- LDA and LHLD: from the address that follows the code. MAR is on that address's low byte.
;      With the low byte in A, MAR is on the high byte: that is just what LMP wants
        PLACE $3A               ; LDA nn
        LDA M+
        LMP
        LDA M+
        STA AA
        NEXT 3
        PLACE $2A               ; LHLD nn
        LDA M+
        LMP
        LDA M+
        STA LL
        ATCODE                  ; back to the address's low byte, and the same again
        INM
        LDA M+
        LMP
        INM                     ; H is the second byte there
        LDA M+
        STA HH
        NEXT 3

; ---- STA and SHLD: to the address that follows the code. Its low byte is kept in TL, and
;      its high byte is planted in SCR for the store, as for a pair of registers
        MACRO PLANTNN
        LOWBYTE
        ATCODE
        INM
        INM
        LDA M+
        LML TL,#>SCR
        STA M+
        ENDM
        PLACE $32               ; STA nn
        PLANTNN
        LDA AA
        ATPLANT TL
        STA M+
        NEXT 3
        PLACE $22               ; SHLD nn
        PLANTNN
        LDA LL
        ATPLANT TL
        STA M+
        LDA HH                  ; and H goes to the byte after it
        ATPLANT TL
        INM
        STA M+
        NEXT 3

; ---- XCHG: D and E change places with H and L
        PLACE $EB               ; XCHG
        LDA LL
        STA TL
        LDA EE
        STA LL
        LDA TL
        STA EE
        LDA HH
        STA TL
        LDA DD
        STA HH
        LDA TL
        STA DD
        NEXT1

; ---- ADD, ADC, SUB, SBB, ANA, XRA, ORA and CMP. Each is three times over: with a register,
;      with the byte at the address in H and L, and with the byte after the code. So the sum
;      itself is a macro that starts with the other number in A.
;
;      Each leaves the answer in A (but for CMP) and in ZR, the carry in CF, and in MK what was
;      done. After ADD to SBB and CMP the other number is in HX, for the half carry: HALF, below.
;      SBB A makes $FF of a carry and 0 of none, and leaves the carry as it was.
;
;      AA, HX, ZR and MK are side by side. So LDA AA+ and SUB M+ are A less the number in HX,
;      STA M+ puts the answer in ZR, and STI the mark in MK.
        MACRO DOADD
        STA HX
        ADDS AA
        STA ZR+
        STI #K_ADD
        SBB A
        STA CF
        ENDM
        MACRO DOSUB
        STA HX
        LDA AA+
        SUB M+
        STA M+
        STI #K_SUB
        STA AA
        SBB A
        STA CF
        ENDM
        MACRO DOCMP             ; SUB, with A left as it was
        STA HX
        LDA AA+
        SUB M+
        STA M+
        STI #K_SUB
        SBB A
        STA CF
        ENDM
; with the 8080's carry coming in: $FF doubled turns this machine's carry on, and 0 does not. What is
; left in A, $FE or 0, has the bit that K_ADC has and K_ADD has not, or the other way round
        MACRO DOADC
        STA HX
        LDA CF
        ADD A
        AND #$40
        OR  #K_ADD
        STA MK
        LDA AA+
        ADC M+
        STA M+
        STA AA
        SBB A
        STA CF
        ENDM
        MACRO DOSBB
        STA HX
        LDA CF
        ADD A
        AND #$40
        XOR #K_SUB
        STA MK
        LDA AA+
        SBB M+
        STA M+
        STA AA
        SBB A
        STA CF
        ENDM
        MACRO DOANA             ; the 8080's half carry after ANA is bit 3 of the two numbers ORed
        STA HX
        OR  AA
        ADD A                   ; (so that bit is bit 4 now, which is K_ON less K_OFF)
        AND #$10
        OR  #K_OFF
        STA MK
        LDA AA+
        AND M+
        STA M+
        STA AA
        STC CF,#0               ; no carry
        ENDM
        MACRO ANSWER            ; XRA and ORA: no carry and no half carry
        STA ZR+
        STI #K_OFF
        STC CF,#0
        ENDM
        MACRO DOXRA
        XOR AA
        STA AA
        ANSWER
        ENDM
        MACRO DOORA
        OR  AA
        STA AA
        ANSWER
        ENDM

; with a register
        MACRO ADDR
        LDA \1
        DOADD
        NEXT1
        ENDM
        MACRO ADCR
        LDA \1
        DOADC
        NEXT1
        ENDM
        MACRO SUBR
        LDA \1
        DOSUB
        NEXT1
        ENDM
        MACRO SBBR
        LDA \1
        DOSBB
        NEXT1
        ENDM
        MACRO ANAR
        LDA \1
        DOANA
        NEXT1
        ENDM
        MACRO XRAR
        LDA \1
        DOXRA
        NEXT1
        ENDM
        MACRO ORAR
        LDA \1
        DOORA
        NEXT1
        ENDM
        MACRO CMPR
        LDA \1
        DOCMP
        NEXT1
        ENDM
        PLACE $80               ; ADD B
        ADDR BB
        PLACE $81               ; ADD C
        ADDR CC
        PLACE $82               ; ADD D
        ADDR DD
        PLACE $83               ; ADD E
        ADDR EE
        PLACE $84               ; ADD H
        ADDR HH
        PLACE $85               ; ADD L
        ADDR LL
        PLACE $87               ; ADD A
        ADDR AA
        PLACE $88               ; ADC B
        ADCR BB
        PLACE $89               ; ADC C
        ADCR CC
        PLACE $8A               ; ADC D
        ADCR DD
        PLACE $8B               ; ADC E
        ADCR EE
        PLACE $8C               ; ADC H
        ADCR HH
        PLACE $8D               ; ADC L
        ADCR LL
        PLACE $8F               ; ADC A
        ADCR AA
        PLACE $90               ; SUB B
        SUBR BB
        PLACE $91               ; SUB C
        SUBR CC
        PLACE $92               ; SUB D
        SUBR DD
        PLACE $93               ; SUB E
        SUBR EE
        PLACE $94               ; SUB H
        SUBR HH
        PLACE $95               ; SUB L
        SUBR LL
        PLACE $97               ; SUB A
        SUBR AA
        PLACE $98               ; SBB B
        SBBR BB
        PLACE $99               ; SBB C
        SBBR CC
        PLACE $9A               ; SBB D
        SBBR DD
        PLACE $9B               ; SBB E
        SBBR EE
        PLACE $9C               ; SBB H
        SBBR HH
        PLACE $9D               ; SBB L
        SBBR LL
        PLACE $9F               ; SBB A
        SBBR AA
        PLACE $A0               ; ANA B
        ANAR BB
        PLACE $A1               ; ANA C
        ANAR CC
        PLACE $A2               ; ANA D
        ANAR DD
        PLACE $A3               ; ANA E
        ANAR EE
        PLACE $A4               ; ANA H
        ANAR HH
        PLACE $A5               ; ANA L
        ANAR LL
; ORA A and ANA A only look at A, and XRA A clears it: they are worth their own lines
        PLACE $A7               ; ANA A
        LDA AA
        STA ZR
        ADD A                   ; (the half carry: bit 3 of A)
        AND #$10
        OR  #K_OFF
        STA MK
        STC CF,#0
        NEXT1
        PLACE $A8               ; XRA B
        XRAR BB
        PLACE $A9               ; XRA C
        XRAR CC
        PLACE $AA               ; XRA D
        XRAR DD
        PLACE $AB               ; XRA E
        XRAR EE
        PLACE $AC               ; XRA H
        XRAR HH
        PLACE $AD               ; XRA L
        XRAR LL
        PLACE $AF               ; XRA A
        LDA #0
        STA AA
        ANSWER
        NEXT1
        PLACE $B0               ; ORA B
        ORAR BB
        PLACE $B1               ; ORA C
        ORAR CC
        PLACE $B2               ; ORA D
        ORAR DD
        PLACE $B3               ; ORA E
        ORAR EE
        PLACE $B4               ; ORA H
        ORAR HH
        PLACE $B5               ; ORA L
        ORAR LL
        PLACE $B7               ; ORA A
        LDA AA
        ANSWER
        NEXT1
        PLACE $B8               ; CMP B
        CMPR BB
        PLACE $B9               ; CMP C
        CMPR CC
        PLACE $BA               ; CMP D
        CMPR DD
        PLACE $BB               ; CMP E
        CMPR EE
        PLACE $BC               ; CMP H
        CMPR HH
        PLACE $BD               ; CMP L
        CMPR LL
        PLACE $BF               ; CMP A
        CMPR AA
; with the byte at the address in H and L
        MACRO ATHL
        ATPAIR LL
        LDA M+
        ENDM
        PLACE $86               ; ADD M
        ATHL
        DOADD
        NEXT1
        PLACE $8E               ; ADC M
        ATHL
        DOADC
        NEXT1
        PLACE $96               ; SUB M
        ATHL
        DOSUB
        NEXT1
        PLACE $9E               ; SBB M
        ATHL
        DOSBB
        NEXT1
        PLACE $A6               ; ANA M
        ATHL
        DOANA
        NEXT1
        PLACE $AE               ; XRA M
        ATHL
        DOXRA
        NEXT1
        PLACE $B6               ; ORA M
        ATHL
        DOORA
        NEXT1
        PLACE $BE               ; CMP M
        ATHL
        DOCMP
        NEXT1
; with the byte after the code
        PLACE $C6               ; ADI n
        LDA M+
        DOADD
        NEXT 2
        PLACE $CE               ; ACI n
        LDA M+
        DOADC
        NEXT 2
        PLACE $D6               ; SUI n
        LDA M+
        DOSUB
        NEXT 2
        PLACE $DE               ; SBI n
        LDA M+
        DOSBB
        NEXT 2
        PLACE $E6               ; ANI n
        LDA M+
        DOANA
        NEXT 2
        PLACE $EE               ; XRI n
        LDA M+
        DOXRA
        NEXT 2
        PLACE $F6               ; ORI n
        LDA M+
        DOORA
        NEXT 2
        PLACE $FE               ; CPI n
        LDA M+
        DOCMP
        NEXT 2

; ---- INR and DCR: one more, one less. The carry is left alone
        MACRO INR
        INC \1
        STA ZR+
        STI #K_INR
        NEXT1
        ENDM
        MACRO DCR
        DEC \1
        STA ZR+
        STI #K_DCR
        NEXT1
        ENDM
        PLACE $04               ; INR B
        INR BB
        PLACE $0C               ; INR C
        INR CC
        PLACE $14               ; INR D
        INR DD
        PLACE $1C               ; INR E
        INR EE
        PLACE $24               ; INR H
        INR HH
        PLACE $2C               ; INR L
        INR LL
        PLACE $3C               ; INR A
        INR AA
        PLACE $05               ; DCR B
        DCR BB
        PLACE $0D               ; DCR C
        DCR CC
        PLACE $15               ; DCR D
        DCR DD
        PLACE $1D               ; DCR E
        DCR EE
        PLACE $25               ; DCR H
        DCR HH
        PLACE $2D               ; DCR L
        DCR LL
        PLACE $3D               ; DCR A
        DCR AA
; the byte at the address in H and L. INC M+ changes it where it is, so nothing has to be planted
        PLACE $34               ; INR M
        ATPAIR LL
        INC M+
        STA ZR+
        STI #K_INR
        NEXT1
        PLACE $35               ; DCR M
        ATPAIR LL
        DEC M+
        STA ZR+
        STI #K_DCR
        NEXT1

; ---- INX and DCX: a pair one more, one less. No flag changes. Only one time in 256 does the
;      high byte change
        PLACE $03               ; INX B
        INC CC
        JNZ INXB1
        INC BB
INXB1:  NEXT1
        PLACE $13               ; INX D
        INC EE
        JNZ INXD1
        INC DD
INXD1:  NEXT1
        PLACE $23               ; INX H
        INC LL
        JNZ INXH1
        INC HH
INXH1:  NEXT1
        PLACE $33               ; INX SP
        INC SPL
        JNZ INXSP1
        INC SPH
INXSP1: NEXT1
        MACRO LESS1             ; adding $FF leaves the carry on unless it borrowed. \2 is the next line
        LDA #$FF
        ADDS \1
        JC  \2
        ENDM
        PLACE $0B               ; DCX B
        LESS1 CC,DCXB1
        DEC BB
DCXB1:  NEXT1
        PLACE $1B               ; DCX D
        LESS1 EE,DCXD1
        DEC DD
DCXD1:  NEXT1
        PLACE $2B               ; DCX H
        LESS1 LL,DCXH1
        DEC HH
DCXH1:  NEXT1
        PLACE $3B               ; DCX SP
        LESS1 SPL,DCXSP1
        DEC SPH
DCXSP1: NEXT1

; ---- DAD: a pair is added to H and L. Only the carry changes
        MACRO DAD
        LDA \2
        ADDS LL
        LDA \1
        ADCS HH
        SBB A
        STA CF
        NEXT1
        ENDM
        PLACE $09               ; DAD B
        DAD BB,CC
        PLACE $19               ; DAD D
        DAD DD,EE
        PLACE $29               ; DAD H
        DAD HH,LL
        PLACE $39               ; DAD SP
        DAD SPH,SPL

; ---- The four rotates of A. Only the carry changes. SHR A is this machine's own rotate: A
;      goes one bit to the right through the carry. ADD A and ADC A go to the left
        PLACE $07               ; RLC: the top bit goes round to the bottom, and to the carry
        LDA AA
        ADD A
        SBB A                   ; (this machine's carry stays as it is)
        STA CF
        LDA AA
        ADC A
        STA AA
        NEXT1
        PLACE $0F               ; RRC: the bottom bit goes round to the top, and to the carry
        LDA AA
        SHR A
        SBB A
        STA CF
        LDA AA
        SHR A
        STA AA
        NEXT1
        PLACE $17               ; RAL: to the left through the carry
        LDA CF
        ADD A                   ; this machine's carry = the 8080's
        LDA AA
        ADC A
        STA AA
        SBB A
        STA CF
        NEXT1
        PLACE $1F               ; RAR: to the right through the carry
        LDA CF
        ADD A
        LDA AA
        SHR A
        STA AA
        SBB A
        STA CF
        NEXT1

; ---- CMA, STC and CMC
        PLACE $2F               ; CMA
        LDA AA
        XOR #$FF
        STA AA
        NEXT1
        PLACE $37               ; STC
        STC CF,#$FF
        NEXT1
        PLACE $3F               ; CMC
        LDA CF
        XOR #$FF
        STA CF
        NEXT1

; ---- The half carry, which only DAA and PUSH PSW ask for: A = $10 if it is on, 0 if not.
;      It is the carry out of the low digit of a sum (hex digits), and it can be told afterwards. After
;      an add it is on if the answer's low digit is less than that of the number added: it went
;      round. If a carry was added too, then also if the two are the same. A subtract on an 8080 adds the
;      other number's complement, and a carry unless there was a borrow: so the same holds, with the
;      digit turned over. MK says all of it. Its top bit: the number is in HX. The bit below: a
;      carry was added too. The low four: what to XOR the digit with.
;      If the top bit is off, the low five are the digit itself. An INR added 1, and a DCR 15. With
;      0 the answer is never less, and with 16 always
        LOOSE
HALF:   LDA MK
        JZ  HALF3
        JN  HALF2
        AND #$1F
HALF1:  STA WL
        LDA ZR
        AND #15
        SUB WL                  ; the carry is on if the answer's digit is less
        SBB A
        AND #$10
        RET HALF
        LOOSE
HALF2:  XOR HX
        AND #15
        STA WL
        LDA MK
        ADD A
        ADD A                   ; this machine's carry = the bit that says a carry was added
        LDA WL
        ADC #0                  ; "less, or the same" is "less than one more"
        JMP HALF1
        LOOSE
HALF3:  LDA HX                  ; K_ODD: the flags are here as POP PSW found them
        AND #$10
        RET HALF

; ---- DAA makes A two decimal digits after an add. The number it adds is put together in VV: 6 if
;      the low digit is over 9 or there was a half carry, and $60 if A is over $99 or there
;      was a carry
        PLACE $27               ; DAA
        CALL HALF
        JNZ DAA1
        LDA AA
        AND #15
        SUB #10
        LDA #0                  ; (the carry stays)
        JC  DAA2
DAA1:   LDA #6
DAA2:   STA VV
        LDA CF
        JNZ DAA3
        LDA AA
        SUB #$9A
        JC  DAA4
DAA3:   LDA #$60
        ORS VV
        STC CF,#$FF
DAA4:   LDA VV                  ; an add like any other, but that the carry is known already
        STA HX
        ADDS AA
        STA ZR+
        STI #K_ADD
        NEXT1

; ---- JMP, and a jump on a flag. If it does not jump, its address is never needed.
;      Which comes first, the address or the test? Fetching its low byte first costs 4 steps for nothing if
;      it does not jump, and saves 7 if it does. JNZ closes loops, and in CP/M's own programs
;      it mostly jumps: there the byte comes first. JZ, JC and JNC mostly look for something seldom, and go on: there the test does
        PLACE $C3               ; JMP nn
JUMP:   LOWBYTE
JTAKE:  TAKE
        DISP
        PLACE $CB               ; (an 8080 takes this code for JMP too)
        JMP JUMP
        PLACE $C2               ; JNZ nn
        LOWBYTE
        LDA ZR
        JZ  JNZ1
        TAKE
        DISP JMP
JNZ1:   NEXT 3
        MACRO BACK              ; the test moved MAR: back to the byte after the code, and then TAKE
        ATCODE
        INM
        LOWBYTE
        TAKE
        ENDM
        PLACE $CA               ; JZ nn
        LDA ZR
        JNZ JZ1
        BACK
        DISP JMP
JZ1:    NEXT 3
        PLACE $D2               ; JNC nn
        LDA CF
        JNZ JNC1
        BACK
        DISP JMP
JNC1:   NEXT 3
        PLACE $DA               ; JC nn
        LDA CF
        JZ  JC1
        BACK
        DISP JMP
JC1:    NEXT 3
        PLACE $E2               ; JPO nn
        LOWBYTE
        EVEN1 JPO2,JPO1
JPO1:   EVEN2
        JZ  JTAKE
JPO2:   NEXT 3
        PLACE $EA               ; JPE nn
        LOWBYTE
        EVEN1 JTAKE,JPE1
JPE1:   EVEN2
        JNZ JTAKE
        NEXT 3
        PLACE $F2               ; JP nn
        LOWBYTE
        SIGN JTAKE,JP1
JP1:    JNN JTAKE
        NEXT 3
        PLACE $FA               ; JM nn
        LOWBYTE
        SIGN JM2,JM1
JM1:    JN  JTAKE
JM2:    NEXT 3

; ---- CALL: the address after the instruction goes on the stack, and then it is a jump
        MACRO PUSHPC            ; PC + \1, to where SP is already
        PLANT SPH,SPL
        LDA PCL
        ADD #\1
        ATPLANT SPL
        STA M+
        LDA PCH
        ADC #0                  ; (nothing in between touched the carry)
        ATPLANT SPL             ; the high byte goes one above the low one
        INM
        STA M+
        ENDM
        PLACE $CD               ; CALL nn
CALL1:  LOWBYTE
CALLT:  SPDOWN CALL2
CALL2:  PUSHPC 3
        TAKE
        DISP
        PLACE $DD               ; (an 8080 takes these three codes for CALL too)
        JMP CALL1
        PLACE $ED
        JMP CALL1
        PLACE $FD
        JMP CALL1
        PLACE $C4               ; CNZ nn
        LOWBYTE
        LDA ZR
        JNZ CALLT
        NEXT 3
        PLACE $CC               ; CZ nn
        LOWBYTE
        LDA ZR
        JZ  CALLT
        NEXT 3
        PLACE $D4               ; CNC nn
        LOWBYTE
        LDA CF
        JZ  CALLT
        NEXT 3
        PLACE $DC               ; CC nn
        LOWBYTE
        LDA CF
        JNZ CALLT
        NEXT 3
        PLACE $E4               ; CPO nn
        LOWBYTE
        EVEN1 CPO2,CPO1
CPO1:   EVEN2
        JZ  CALLT
CPO2:   NEXT 3
        PLACE $EC               ; CPE nn
        LOWBYTE
        EVEN1 CALLT,CPE1
CPE1:   EVEN2
        JNZ CALLT
        NEXT 3
        PLACE $F4               ; CP nn
        LOWBYTE
        SIGN CALLT,CP1
CP1:    JNN CALLT
        NEXT 3
        PLACE $FC               ; CM nn
        LOWBYTE
        SIGN CM2,CM1
CM1:    JN  CALLT
CM2:    NEXT 3

; ---- RET: two bytes off the stack, to PC. The four that are used most have their own copy
        PLACE $C9               ; RET
RETT:   LDA SPL+
        PULL PCL,RET1
RET1:   PULL PCH,RET2
RET2:   ATCODE
        DISP
        PLACE $D9               ; (an 8080 takes this code for RET too)
        JMP RETT
        PLACE $C0               ; RNZ
        LDA ZR
        JZ  RNZ3
        LDA SPL+
        PULL PCL,RNZ1
RNZ1:   PULL PCH,RNZ2
RNZ2:   ATCODE
        DISP JMP
RNZ3:   NEXT1
        PLACE $C8               ; RZ
        LDA ZR
        JNZ RZ3
        LDA SPL+
        PULL PCL,RZ1
RZ1:    PULL PCH,RZ2
RZ2:    ATCODE
        DISP JMP
RZ3:    NEXT1
        PLACE $D0               ; RNC
        LDA CF
        JNZ RNC3
        LDA SPL+
        PULL PCL,RNC1
RNC1:   PULL PCH,RNC2
RNC2:   ATCODE
        DISP JMP
RNC3:   NEXT1
        PLACE $D8               ; RC
        LDA CF
        JZ  RC3
        LDA SPL+
        PULL PCL,RC1
RC1:    PULL PCH,RC2
RC2:    ATCODE
        DISP JMP
RC3:    NEXT1
        PLACE $E0               ; RPO
        EVEN1 RPO2,RPO1
RPO1:   EVEN2
        JZ  RETT
RPO2:   NEXT1
        PLACE $E8               ; RPE
        EVEN1 RETT,RPE1
RPE1:   EVEN2
        JNZ RETT
        NEXT1
        PLACE $F0               ; RP
        SIGN RETT,RP1
RP1:    JNN RETT
        NEXT1
        PLACE $F8               ; RM
        SIGN RM2,RM1
RM1:    JN  RETT
RM2:    NEXT1

; ---- RST: a call of one byte, to address 0, 8, 16 and so on. RST 7 is at the top, with NOP
        MACRO RST
        LDA #\1
        STA TL
        JMP RSTGO
        ENDM
        PLACE $C7               ; RST 0
        RST 0
        PLACE $CF               ; RST 1
        RST 8
        PLACE $D7               ; RST 2
        RST 16
        PLACE $DF               ; RST 3
        RST 24
        PLACE $E7               ; RST 4
        RST 32
        PLACE $EF               ; RST 5
        RST 40
        PLACE $F7               ; RST 6
        RST 48
        LOOSE
RSTGO:  SPDOWN RSTGO1
RSTGO1: PUSHPC 1
        LDA #0
        STA PCH
        LDA TL
        STA PCL+
        LMP
        DISP

; ---- PCHL and SPHL: H and L to PC, or to SP
        PLACE $E9               ; PCHL
        LDA HH
        STA PCH
        LDA LL
        STA PCL+                ; (MAR is on PCH)
        LMP
        DISP
        PLACE $F9               ; SPHL
        LDA LL
        STA SPL
        LDA HH
        STA SPH
        NEXT1

; ---- PUSH: a pair goes on the stack, its low byte at the lower address
        MACRO PUT               ; \1 is the high one
        PLANT SPH,SPL
        LDA \2
        ATPLANT SPL
        STA M+
        LDA \1
        ATPLANT SPL
        INM
        STA M+
        NEXT1
        ENDM
        PLACE $C5               ; PUSH B
        SPDOWN PUSHB1
PUSHB1: PUT BB,CC
        PLACE $D5               ; PUSH D
        SPDOWN PUSHD1
PUSHD1: PUT DD,EE
        PLACE $E5               ; PUSH H
        SPDOWN PUSHH1
PUSHH1: PUT HH,LL
; PUSH PSW: A, and under it the flags as an 8080 has them in a byte, put together in WL
        PLACE $F5               ; PUSH PSW
        LDA MK
        JZ  PUSHF3
        CALL HALF
        STA WL
        LML ZR,#>PTAB
        LDA M+                  ; the sign, zero, the parity, and bit 1, which is always on
        OR  WL
PUSHF1: STA WL
        LDA CF
        AND #1
        ORS WL
        SPDOWN PUSHF2
PUSHF2: PUT AA,WL
        LOOSE
PUSHF3: LDA HX                  ; odd flags: they are here
        AND #$D4                ; (without the carry, which may have changed since)
        OR  #2
        JMP PUSHF1

; ---- POP: two bytes off the stack, to a pair
        PLACE $C1               ; POP B
        LDA SPL+
        PULL CC,POPB1
POPB1:  PULL BB,POPB2
POPB2:  NEXT1
        PLACE $D1               ; POP D
        LDA SPL+
        PULL EE,POPD1
POPD1:  PULL DD,POPD2
POPD2:  NEXT1
        PLACE $E1               ; POP H
        LDA SPL+
        PULL LL,POPH1
POPH1:  PULL HH,POPH2
POPH2:  NEXT1
; POP PSW: ZR gets a number with the sign and the parity that the flags' byte asks for, and MK the half
; carry. If zero is off, that number is $84, $80, $05 or $01: bits 7 and 2 of the byte, and with no
; sign bit 0 turned over, which makes the parity right and the number not 0
        PLACE $F1               ; POP PSW
        LDA SPL+
        PULL TL,POPF1
POPF1:  PULL AA,POPF2
POPF2:  LDA TL
        AND #$10
        OR  #K_OFF              ; (or K_ON, which is $10 more)
        STA MK
        LDA TL
        SHR A
        SBB A
        STA CF
        LDA TL
        AND #$40
        JNZ POPF4
        LDA TL
        AND #$84
        JN  POPF3
        XOR #1
POPF3:  STA ZR
        NEXT1
; If zero is on, plus and even go with it. A program that uses POP PSW to hand a byte about can ask for
; others, and so does 8080EXM. No number is zero and minus: then ZR is 0, MK is K_ODD, and the byte
; itself is kept in HX, where SIGN, EVEN1 and HALF look for it
        LOOSE
POPF4:  LDA TL
        AND #$84
        XOR #4
        JZ  POPF3
        STC ZR,#0,#K_ODD
        LDA TL
        STA HX
        NEXT1

; ---- XTHL: H and L change places with the two bytes on top of the stack
        PLACE $E3               ; XTHL
        ATPAIR SPL
        LDA M+
        STA TL                  ; what L will be
        ATPAIR SPL
        INM
        LDA M+
        STA VV                  ; and H
        PLANT SPH,SPL
        LDA LL
        ATPLANT SPL
        STA M+
        LDA HH
        ATPLANT SPL
        INM
        STA M+
        LDA TL
        STA LL
        LDA VV
        STA HH
        NEXT1

; ---- IN and OUT: there are no ports. IN reads $FF
        PLACE $DB               ; IN n
        LDA #$FF
        STA AA
        NEXT 2
        PLACE $D3               ; OUT n
        NEXT 2

; ---- EI and DI: there are no interrupts. HLT waits for one, so only reset ends it
        PLACE $F3               ; DI
        NEXT1
        PLACE $FB               ; EI
        NEXT1
        PLACE $76               ; HLT
HALT:   JMP HALT
        PLACE $38               ; (an 8080 takes this code for NOP)
        NEXT1

; ---- What every handler's NEXT jumps to when PC went into the next page, and how start-up
;      goes to the first instruction of all
        LOOSE
NEXTC:  INC PCH
        LML PCL
        LMH A
        DISP
        LOOSE
GO:     ATCODE
        DISP

; ============================================================
;  The BIOS's calls. In bios.asm each is one byte, a code that an 8080 has no
;  instruction for, and here it is handled at that code's place like any instruction.
; ============================================================

; ---- $08: is a key waiting? A = $FF if one is, 0 if not.
;      But first, a changed sector goes to the card. A program that asks for the keyboard
;      may be about to wait a long time, and that is when a card is pulled out
        PLACE $08
        LDA DIRTY
        JZ  CONST1
        STC R_FAIL,#>CONSTF,#<CONSTF
        CALL FLUSH
CONST1: LDA LSR
        AND #1
        JZ  CONST2
        LDA #$FF
CONST2: STA AA
        NEXT1
        LOOSE
CONSTF: CALL LOST
        JMP CONST1

; ---- $10: wait for a key. A = the key, all eight bits of it. (The BIOS takes off the top one. A program
;      that wants files from the line, as XM does, asks here itself)
        PLACE $10
        LDA DIRTY
        JZ  KEYWAIT
        STC R_FAIL,#>CONINF,#<CONINF
        CALL FLUSH
KEYWAIT:
        LDA LSR
        AND #1
        JZ  KEYWAIT
        LDA RBR
        STA AA
        NEXT1
        LOOSE
CONINF: CALL LOST
        JMP KEYWAIT

; ---- $18: send the character in C
        PLACE $18
CONOUT: LDA LSR
        AND #$20
        JZ  CONOUT
        LDA CC
        STA RBR
        NEXT1

; ---- $20 and $28: a record of 128 bytes, from or to the sector that is in SDBUF.
;      The BIOS's 8080 half has worked out, and left in the 8080's registers:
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
        PLACE $20               ; read a record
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
        NEXT1
        LOOSE
RWFAIL: LDA #1
        STA AA
        NEXT1

;      A record that is written goes to the card at once if C is 1, which is how CP/M marks the
;      directory. If not, it waits in SDBUF: three more records of the same sector are likely
;      to follow. It goes when another sector is wanted, when the keyboard is asked for
;      anything, and at a warm start
        MACRO GET               ; a byte from the record to page \1. \2 is the next line
        ATPAIR EE
        LDA M+
        LML TL,#>\1
        STA M+
        INC EE
        JNZ \2
        INC DD
        ENDM
        PLACE $28               ; write a record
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

; ---- $30: a warm start. A program may have used the CCP's memory, so CP/M is read from the
;      card again. The card is started again too: it may be another card
        PLACE $30
        STC R_FAIL,#>WARMF,#<WARMF
        CALL FLUSH
WARM1:  CALL LOADSYS
        NEXT1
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
; PTAB: for every byte, its sign in bit 7, 4 if its parity is even, and 2. That is what an
; 8080 has in its flags' byte for sign and parity, and the bit that is always on.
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
        OR  #2
        STA WL
        LDA VV
        AND #$80
        OR  WL
        LML VV,#>PTAB
        STA M+
        INC VV
        JNZ COLD1
        AT  PTAB                ; and 0 has the zero flag as well
        STI #$46
        STC CF,#0               ; the flags: something that an instruction could have left
        STC ZR,#0,#K_OFF
        STC DIRTY,#0
        CALL LOADSYS
        STC PCL,#<BIOS,#>BIOS   ; and the BIOS's first jump is its cold start
        JMP GO

; ---- Start the card, and read CP/M to where it runs: SYSSECS sectors, from the first of
;      CP/M's part of the card, which is sector 524,288
        LOOSE
LOADSYS:
        STC R_FAIL,#>NOCARD,#<NOCARD
        CALL SDINIT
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
        STC CURV,#0
        RET LOADSYS

; ---- No card, or not one with CP/M: say so, wait for a key, and try again
        LOOSE
NOCARD: AT  SDBUF
        TEXT "\r\nCard?\0"
        CALL SAY
BOOTKEY:
        LDA LSR
        AND #1
        JZ  BOOTKEY
        LDA RBR
        JMP LOADSYS
