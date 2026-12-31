; ============================================================
;  A Z80. A ROM takes this file in, and is a computer that had such a chip: CP/M (ROM bank 9) and the ZX81
;  (ROM bank 15). This file reads a Z80 program out of RAM, an instruction at a time, and does what each one says.
;  docs/z80.md follows one instruction with a prefix from its fetch to the next.
;
;  Three things hold it up:
;     1. The Z80's memory is the machine's RAM, address for address
;     2. An instruction's code is its handler's address, by DISP: PLACE $41 is the code $41
;     3. A byte is stored through the page SCR: the macros PLANT and ATPLANT
;  and there are three more:
;
;  4. THE CODE AFTER A PREFIX is its handler's address too. A Z80 has four codes that are only the
;     beginning of one: $CB, $ED, $DD and $FD. DISP can jump to 256 places, and the first byte of an
;     instruction has them all. So the prefix's own handler makes an address of the second byte, puts it into the two
;     cells JH and JL, and RET goes there: that is all that RET does. The low byte is the code itself. The page is the
;     code's last three bits, turned over, in one of the 2K blocks from $2000 up:
;        $CB   page $20 to $27     $ED   page $28 to $2F     $DD and $FD   page $30 to $37
;     So these places are 8 bytes apart. PLACE $CB,$3F is the code $3F after $CB. The last three bits are
;     turned over because the place of the code $FF is $1FFF: RST 38 has that byte, and the 7 before $2007
;
;  5. $DD AND $FD SHARE THEIR HANDLERS. The one means IX and the other IY, and all else is the same. The prefix's handler
;     puts the address of the right pair of cells into XP, and LML XP points MAR at the pair's low byte.
;     That takes no more steps than to name the cell would
;
;  6. THE FLAGS are noted down and not worked out, in four cells: ZR, the answer. HX, the
;     number that was added or taken away. MK, what was done. CF, the carry. A Z80 has two flags that an 8080 has not:
;     N, "it was a subtract", which MK knows, and in place of the parity, after a sum, the overflow. That
;     can be told afterwards too. The number before the sum is the answer less HX, or plus it, and an overflow is a
;     sign that two numbers with the same sign could not give.
;     Some instructions change H and N but leave S, Z and P/V as they were: ADD HL, RLCA and its like, CPL, SCF,
;     CCF. They leave a second note, in N1 and N3, and turn on the bit K_HN in MK. The next sum
;     stores a new MK, and with that the second note is gone
;
;  Bits 3 and 5 of F, which Zilog's manual says nothing of, are not as on the chip: they are 0, or what POP AF gave.
;
;  WHAT THE ROM THAT TAKES THIS IN MUST GIVE, before the INCLUDE:
;     SCR        a page of RAM of its own, for the stores
;     PTAB       and another: for every byte its sign, its zero flag, and 4 if its parity is even. z80-start.asm fills it
;     LCR        the UART's line control register
;     cells      $00 to $34, $49, $4A and $76 to $85 are given here. The others are the ROM's
;     RETURNS    cells for the ways back
;     macros     for a ROM that has to do something now and then, and wants to know how much of the program has been done. They may
;                be empty, and then cost nothing. A jump comes in two halves:
;                JUMPED n   it will be taken, and nothing of it has been done yet. PC is still on the jump. So the ROM may
;                           go away here and begin the same instruction again later. A and MAR are free. n is for a CALL
;                           and the like, which takes longer than a jump
;                JUMPEDM n  the same, but MAR has to be on the byte after the code again. Only JR has it
;                LANDED     A is the low half of where the jump goes, and has to stay that
;                LANDEDJ    the same, and MAR is on PCH and has to be again, and the carry stays
;                LANDEDR    PC says already where it goes. A and MAR are free
;                BLOCKED x  in LDIR and its like, before every byte. Nothing of it has been done. If the ROM wants to go
;                           away, it goes to x, and from there BC, DE and HL are right for beginning the instruction again.
;                           x is AGAIN, or a few lines that go to AGAIN
;                PORTBC     A = what IN reads from the port that BC names
;  a file, ports.asm, in the ROM's own folder, with these five: IN A,(n), OUT (n),A, DI, EI and HALT. It is taken in
;  beside the stack;
;  and after the INCLUDE:
;     COLD       where the ROM starts: see NOP
;     AGAIN      only if BLOCKED ever goes there
; ============================================================

; ---- page $FE: the 16 registers. The low half of a pair comes first, so that LDA low+ and LMP point MAR
;      at the address in the pair. The first eight have ADCS, XOR and the short STC:
CC      = $00           ; B and C, D and E, H and L. H is among the first eight for the sake of ADD HL:
BB      = $01           ;   ADCS HH
EE      = $02
DD      = $03
LL      = $04
HH      = $05
CF      = $06           ; the carry flag: 0 or $FF. (AND, OR and XOR turn it off with STC)
JH      = $07           ; after a prefix: the page of the handler,
SDS     = JH            ;   (and to the card it is the byte on its way there or back: ADCS SDS)
JL      = $08           ;   and its low byte, which is the code
TL      = JL            ; a byte to hand: between two instructions nobody needs it
R_J     = JH            ; RET J goes to the address in these two
PCL     = $09           ; PC
PCH     = $0A
SPL     = $0B           ; SP
SPH     = $0C
AA      = $0D           ; A, and the flags but for the carry. These four stay together, in this order:
HX      = $0E           ;   the number that was added, taken away or compared,
ZR      = $0F           ;   the answer,
; ---- page $FE: cells
MK      = $10           ;   and what was done. (It is no register, and need not be: it is stored right after ZR, with STI)
;                           MK is made of bits:
K_HN    = $20           ;   H and N are not as the rest says: they are in N1 and N3
;                           $80  a sum of 8 bits: H and the overflow come from ZR and HX
;                           $40  with $80: a carry was added too. Without: a sum of 16 bits, see M1
;                           $10  with $80: P/V is the bit $04. Without: H is on
;                           $08  with $80: the number was 1, and HX is not in use. Without: P/V is the bit $04
;                           $02  N: it was a subtract
;                           $01  always on, for a MK of 0 (but for K_HN) is K_ODD
K_ADD   = $81           ;   HX was added
K_SUB   = $83           ;   HX was taken away, or compared
K_CIN   = $40           ;   (and a carry too)
K_INC   = $89           ;   one more
K_DEC   = $8B           ;   one less
K_CPI   = $93           ;   CPI: a compare, but P/V says whether BC is 0
K_ADC16 = $41           ;   ADC HL
K_SBC16 = $43           ;   SBC HL
K_LOG   = $01           ;   P/V is the parity, and H is off: OR, XOR, the shifts
K_AND   = $11           ;   P/V is the parity, and H is on: AND, BIT
K_P0    = $09           ;   H and P/V are off: LDI at its end, LD A,I
K_PV    = $04           ;   (P/V on, for K_CPI and K_P0)
K_ODD   = 0             ;   all of them are in HX, as POP AF found them
N1      = $11           ; H and N, if K_HN is on. H is bit 4 of N1 XOR N3. N is off, but for one pair of numbers that
N3      = $12           ;   no ADD HL can leave: $FF and $EF, which is CPL's, with both flags on
M1      = $13           ; a sum of 16 bits: H before it. HX is the high half of what was added,
M3      = $14           ;   and here is H after it
XP      = $15           ; IXL or IYL: which pair of cells the prefix meant
VV      = $16           ; a byte to hand
WL      = $17           ; and another
EL      = $18           ; and an address
EH      = $19
TA      = $1A           ; for the flags: the number before the sum,
TN      = $1B           ;   the number that was added or taken away,
TR      = $1C           ;   and the answer
FW      = $1D           ; the flags' byte, while it is put together
IXL     = $1E
IXH     = $1F
IYL     = $20
IYH     = $21
XONE    = $22           ; the other set of registers, 6 cells in the same order as the first: here, or in XTWO. See EXX
XWHICH  = $28           ; which it is: 0 for XONE
AWHICH  = $29           ;   and 0 for AONE, where A' and F' are
II      = $2A           ; I, which keeps what it was given
RR      = $2B           ; R, which changes whenever it is read and while a key is waited for,
RTOP    = $2C           ;   and its top bit, which stays as LD R,A left it
MASKS   = $2D           ; 8 cells: 1, 2, 4 ... $80
R_ROT   = $49           ; where a rotate of a byte in memory goes on: whoever asks for the rotate says first
XTWO    = $76           ; 6 cells
AONE    = $7C           ; A' and the notes on F': 5 cells, which are AA, HX, ZR, MK and CF
ATWO    = $81           ; 5 cells

; ---- the places of the codes after a prefix: page = (code AND 7) XOR this
        PREFIX $CB,$27
        PREFIX $ED,$2F
        PREFIX $DD,$37          ; ($FD has the same)

; ============================================================
;  Macros
; ============================================================

; ---- The next instruction, when PC is on the last byte of this one: 6 steps. NXD adds 1 to PC, all 16 bits of it, points MAR there and
;      jumps to the place that the code there names. Once in 256 times PC has come to a new page. Then NXD does all but the jump, and
;      the two lines behind it do that
        MACRO NEXT1
        NXD PCL
        LDA PCL+
        LMPD
        ENDM

; ---- The same when PC still names the code of an instruction of \1 bytes, 2 to 4. 9 steps. A number after the code is read with
;      LDA M+, for MAR is on it: that and NEXT 2 are 11 steps, where NXA PCL and NEXT1 are 12. An address after the code has two bytes, each
;      goes to a cell, and that takes MAR off the program. NXA finds the way back by itself: there it is the shorter one.
;      (If something on the expansion header asks, by /IRQ, only LMPD JNC and LMPD JNZ hear it, and do not jump. That is here, in JP, and
;      in JR forwards, or on the spot. Nothing asks today)
        MACRO NEXT
        LDA #\1
        ADDS PCL
        LMPD JNC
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

; ---- MAR = the code that is being done, and the first, second or third byte after it
        MACRO ATCODE
        LDA PCL+
        LMP
        ENDM
        MACRO ATCODE1
        ATCODE
        INM
        ENDM
        MACRO ATCODE2
        ATCODE
        INM
        INM
        ENDM
        MACRO ATCODE3
        ATCODE
        INM
        INM
        INM
        ENDM

; ---- MAR = the low half of IX or IY, whichever the prefix meant, or the high half. A is left alone
        MACRO ATXYL
        LML XP
        ENDM
        MACRO ATXYH
        LML XP
        INM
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
        LMPA
        STA \1
        INC SPL
        JNZ \2
        INC SPH                 ; one time in 256
        LDA SPL+
        ENDM
; ---- Two bytes, a pair, in one go: LDA SPL+, PULLLO low, PULLHI high,next line. NXA is the step from the one to the other. (Afterwards A
;      is not SPL)
        MACRO PULLLO
        LMPA
        STA \1
        NXA SPL
        ENDM
        MACRO PULLHI
        STA \1
        INC SPL
        JNZ \2
        INC SPH
        ENDM

; ---- For a jump or a call. The address after the code has its low byte first: that goes to TL
        MACRO LOWBYTE
        LDA M+
        STA TL
        ENDM

; ---- And then PC = that address, for a call: the high byte is fetched now. Then MAR = PC too, and DISP, both by LMPD.
        MACRO TAKE
        ATCODE2
        LDA M+
        STA PCH
        LDA TL
        LANDED
        STA PCL+                ; (MAR is on PCH)
        LMPD
        ENDM
; ---- The same for a jump, all of it: PC names the code still, and JUMPED has been. PC walks over the address, and then goes there.
        MACRO WALKTO
        NXA PCL
        STA TL
        NXA PCL
        STA PCH
        LDA TL
        LANDED
        STA PCL+
        LMPD \1                 ; (JMP is "always", as with nothing. But the assembler takes LMPD alone for the end of a piece,
        ENDM                    ;   and where JMP is written the piece has more to it)

; ---- The sign flag: A's top bit. In A is the answer, whose sign it is, unless POP AF found minus and zero at
;      once: then it is in HX. The answer is 0 then, and MK is K_ODD.
;      \1 is where to go if the answer is a plain 0, which is plus. \2 is the next line
        MACRO SIGN
        LDA ZR+
        JNZ \2
        LDA M+                  ; MK
        AND #$FF-K_HN
        JNZ \1
        LDA HX
        ENDM

; ---- H and N are both off, and S, Z and P/V as they were
        MACRO NOHN
        STC N1,#0,#0
        LDA #K_HN
        ORS MK
        ENDM

; ============================================================
;  The instructions of one byte, or with a number after it, by kind. Each is at the place of its own code.
; ============================================================

; ---- NOP, and where it all starts. A reset starts the ROM at 0, which is the place of code 0.
;      So this handler looks first. The UART's line control register is 0 after a reset and
;      never again.
        PLACE $00               ; NOP
        LDA LCR
        JZ  COLD
        NEXT1
        PLACE $FF               ; RST 38
        LDA #$38
        STA TL
        JMP RSTGO
; ---- LD r,r: one register to another. 4 steps, and the 8 of NEXT1
        MACRO MOV
        LDA \2
        STA \1
        NEXT1
        ENDM
        PLACE $40               ; LD B,B: nothing to do
        NEXT1
        PLACE $41               ; LD B,C
        MOV BB,CC
        PLACE $42               ; LD B,D
        MOV BB,DD
        PLACE $43               ; LD B,E
        MOV BB,EE
        PLACE $44               ; LD B,H
        MOV BB,HH
        PLACE $45               ; LD B,L
        MOV BB,LL
        PLACE $47               ; LD B,A
        MOV BB,AA
        PLACE $48               ; LD C,B
        MOV CC,BB
        PLACE $49               ; LD C,C: nothing to do
        NEXT1
        PLACE $4A               ; LD C,D
        MOV CC,DD
        PLACE $4B               ; LD C,E
        MOV CC,EE
        PLACE $4C               ; LD C,H
        MOV CC,HH
        PLACE $4D               ; LD C,L
        MOV CC,LL
        PLACE $4F               ; LD C,A
        MOV CC,AA
        PLACE $50               ; LD D,B
        MOV DD,BB
        PLACE $51               ; LD D,C
        MOV DD,CC
        PLACE $52               ; LD D,D: nothing to do
        NEXT1
        PLACE $53               ; LD D,E
        MOV DD,EE
        PLACE $54               ; LD D,H
        MOV DD,HH
        PLACE $55               ; LD D,L
        MOV DD,LL
        PLACE $57               ; LD D,A
        MOV DD,AA
        PLACE $58               ; LD E,B
        MOV EE,BB
        PLACE $59               ; LD E,C
        MOV EE,CC
        PLACE $5A               ; LD E,D
        MOV EE,DD
        PLACE $5B               ; LD E,E: nothing to do
        NEXT1
        PLACE $5C               ; LD E,H
        MOV EE,HH
        PLACE $5D               ; LD E,L
        MOV EE,LL
        PLACE $5F               ; LD E,A
        MOV EE,AA
        PLACE $60               ; LD H,B
        MOV HH,BB
        PLACE $61               ; LD H,C
        MOV HH,CC
        PLACE $62               ; LD H,D
        MOV HH,DD
        PLACE $63               ; LD H,E
        MOV HH,EE
        PLACE $64               ; LD H,H: nothing to do
        NEXT1
        PLACE $65               ; LD H,L
        MOV HH,LL
        PLACE $67               ; LD H,A
        MOV HH,AA
        PLACE $68               ; LD L,B
        MOV LL,BB
        PLACE $69               ; LD L,C
        MOV LL,CC
        PLACE $6A               ; LD L,D
        MOV LL,DD
        PLACE $6B               ; LD L,E
        MOV LL,EE
        PLACE $6C               ; LD L,H
        MOV LL,HH
        PLACE $6D               ; LD L,L: nothing to do
        NEXT1
        PLACE $6F               ; LD L,A
        MOV LL,AA
        PLACE $78               ; LD A,B
        MOV AA,BB
        PLACE $79               ; LD A,C
        MOV AA,CC
        PLACE $7A               ; LD A,D
        MOV AA,DD
        PLACE $7B               ; LD A,E
        MOV AA,EE
        PLACE $7C               ; LD A,H
        MOV AA,HH
        PLACE $7D               ; LD A,L
        MOV AA,LL
        PLACE $7F               ; LD A,A: nothing to do
        NEXT1
; ---- LD r,(HL): the byte at the address in H and L, to a register
        MACRO MOVFROM
        LDA LL+
        LMPA
        STA \1
        NEXT1
        ENDM
        PLACE $46               ; LD B,(HL)
        MOVFROM BB
        PLACE $4E               ; LD C,(HL)
        MOVFROM CC
        PLACE $56               ; LD D,(HL)
        MOVFROM DD
        PLACE $5E               ; LD E,(HL)
        MOVFROM EE
        PLACE $66               ; LD H,(HL)
        MOVFROM HH
        PLACE $6E               ; LD L,(HL)
        MOVFROM LL
        PLACE $7E               ; LD A,(HL)
        MOVFROM AA
; ---- LD (HL),r: a register to the address in H and L
        MACRO MOVTO
        PLANT HH,LL
        LDA \1
        ATPLANT LL
        STA M+
        NEXT1
        ENDM
        PLACE $70               ; LD (HL),B
        MOVTO BB
        PLACE $71               ; LD (HL),C
        MOVTO CC
        PLACE $72               ; LD (HL),D
        MOVTO DD
        PLACE $73               ; LD (HL),E
        MOVTO EE
        PLACE $74               ; LD (HL),H
        MOVTO HH
        PLACE $75               ; LD (HL),L
        MOVTO LL
        PLACE $77               ; LD (HL),A
        MOVTO AA
; ---- LD r,n: the byte after the code, to a register or to the address in H and L
        MACRO MVI
        LDA M+
        STA \1
        NEXT 2
        ENDM
        PLACE $06               ; LD B,n
        MVI BB
        PLACE $0E               ; LD C,n
        MVI CC
        PLACE $16               ; LD D,n
        MVI DD
        PLACE $1E               ; LD E,n
        MVI EE
        PLACE $26               ; LD H,n
        MVI HH
        PLACE $2E               ; LD L,n
        MVI LL
        PLACE $3E               ; LD A,n
        MVI AA
        PLACE $36               ; LD (HL),n
        LDA M+
        STA TL
        PLANT HH,LL
        LDA TL
        ATPLANT LL
        STA M+
        NEXT 2
; ---- LD rr,nn: the two bytes after the code, to a pair. The low byte comes first
        MACRO LXI
        NXA PCL
        STA \2
        NXA PCL
        STA \1
        NEXT1
        ENDM
        PLACE $01               ; LD BC,nn
        LXI BB,CC
        PLACE $11               ; LD DE,nn
        LXI DD,EE
        PLACE $21               ; LD HL,nn
        LXI HH,LL
        PLACE $31               ; LD SP,nn
        LXI SPH,SPL
; ---- LD A,(BC), LD A,(DE), and the other way
        PLACE $0A               ; LD A,(BC)
        LDA CC+
        LMPA
        STA AA
        NEXT1
        PLACE $1A               ; LD A,(DE)
        LDA EE+
        LMPA
        STA AA
        NEXT1
        PLACE $02               ; LD (BC),A
        PLANT BB,CC
        LDA AA
        ATPLANT CC
        STA M+
        NEXT1
        PLACE $12               ; LD (DE),A
        PLANT DD,EE
        LDA AA
        ATPLANT EE
        STA M+
        NEXT1
; ---- LD A,(nn) and LD HL,(nn): from the address that follows the code. MAR is on that address's low byte.
;      With the low byte in A, MAR is on the high byte: that is just what LMP wants
        PLACE $3A               ; LD A,(nn)
        LDA M+
        LMPA
        STA AA
        NEXT 3
        PLACE $2A               ; LD HL,(nn)
        LDA M+
        LMPA
        STA LL
        ATCODE1                 ; back to the address's low byte, and the same again
        LDA M+
        LMP
        INM                     ; H is the second byte there
        LDA M+
        STA HH
        NEXT 3
; ---- LD (nn),A and LD (nn),HL: to the address that follows the code. Its low byte is kept in TL, and
;      its high byte is planted in SCR for the store, as for a pair of registers
        MACRO PLANTNN           ; (PC is on the last byte afterwards)
        NXA PCL
        STA TL
        NXA PCL
        LML TL,#>SCR
        STA M+
        ENDM
        PLACE $32               ; LD (nn),A
        PLANTNN
        LDA AA
        ATPLANT TL
        STA M+
        NEXT1
        PLACE $22               ; LD (nn),HL
        PLANTNN
        LDA LL
        ATPLANT TL
        STA M+
        LDA HH                  ; and H goes to the byte after it
        ATPLANT TL
        INM
        STA M+
        NEXT1
; ---- EX DE,HL
        PLACE $EB               ; EX DE,HL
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
; ---- EXX and EX AF,AF'. The other set has two places, and is in one of them. Then a byte need not wait in a third
;      cell while the two change places: ours goes to the empty place, and the other's comes from the full one.
;      Next time it is the other way round
        MACRO TOONE
        LDA \1
        STA XONE+\1
        LDA XTWO+\1
        STA \1
        ENDM
        MACRO TOTWO
        LDA \1
        STA XTWO+\1
        LDA XONE+\1
        STA \1
        ENDM
        PLACE $D9               ; EXX
        LDA XWHICH
        JNZ EXX1
        TOTWO CC
        TOTWO BB
        TOTWO EE
        TOTWO DD
        TOTWO LL
        TOTWO HH
        STC XWHICH,#1
        NEXT1
        LOOSE
EXX1:   TOONE CC
        TOONE BB
        TOONE EE
        TOONE DD
        TOONE LL
        TOONE HH
        STC XWHICH,#0
        NEXT1
;      A' and F' are kept as the notes on the flags. H and N in N1 and N3, and what M1 and M3 hold after a sum of 16 bits, would be
;      too much to keep: then the notes are made into a byte first, and that into notes as POP AF makes them
        PLACE $08               ; EX AF,AF'
        LDA MK
        AND #K_HN+$40
        JZ  EXAF1
        CALL FLAGS
        CALL SETF
EXAF1:  LDA AWHICH
        JNZ EXAF2
        LDA AA
        STA ATWO
        LDA HX
        STA ATWO+1
        LDA ZR
        STA ATWO+2
        LDA MK
        STA ATWO+3
        LDA CF
        STA ATWO+4
        LDA AONE
        STA AA
        LDA AONE+1
        STA HX
        LDA AONE+4
        STA CF
        LDA AONE+3
        STA MK
        LDA AONE+2
        STA ZR
        STC AWHICH,#1
        NEXT1
        LOOSE
EXAF2:  LDA AA
        STA AONE
        LDA HX
        STA AONE+1
        LDA ZR
        STA AONE+2
        LDA MK
        STA AONE+3
        LDA CF
        STA AONE+4
        LDA ATWO
        STA AA
        LDA ATWO+1
        STA HX
        LDA ATWO+4
        STA CF
        LDA ATWO+3
        STA MK
        LDA ATWO+2
        STA ZR
        STC AWHICH,#0
        NEXT1

; ---- ADD, ADC, SUB, SBC, AND, XOR, OR and CP. Each is six times over: with a register, with the byte at the address
;      in H and L, with the byte after the code, and with half of IX or a byte that IX points to. So the sum
;      itself is a macro that starts with the other number in A.
;
;      Each leaves the answer in A (but for CP) and in ZR, the carry in CF, and in MK what was
;      done. After a sum the other number is in HX. SBB A makes $FF of a carry and 0 of none, and leaves the carry as it was.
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
        MACRO DOCP              ; SUB, with A left as it was
        STA HX
        LDA AA+
        SUB M+
        STA M+
        STI #K_SUB
        SBB A
        STA CF
        ENDM
; with the Z80's carry coming in: $FF doubled turns this machine's carry on, and 0 does not. What is
; left in A, $FE or 0, has the bit K_CIN or has it not
        MACRO DOADC
        STA HX
        LDA CF
        ADD A
        AND #K_CIN
        OR  #K_ADD
        STA MK
        LDA AA+
        ADC M+
        STA M+
        STA AA
        SBB A
        STA CF
        ENDM
        MACRO DOSBC
        STA HX
        LDA CF
        ADD A
        AND #K_CIN
        OR  #K_SUB
        STA MK
        LDA AA+
        SBB M+
        STA M+
        STA AA
        SBB A
        STA CF
        ENDM
        MACRO ANSWER            ; no carry. \1 is the mark
        STA ZR+
        STI #\1
        STC CF,#0
        ENDM
        MACRO DOAND
        AND AA
        STA AA
        ANSWER K_AND
        ENDM
        MACRO DOXOR
        XOR AA
        STA AA
        ANSWER K_LOG
        ENDM
        MACRO DOOR
        OR  AA
        STA AA
        ANSWER K_LOG
        ENDM

; with a register
        MACRO WITH              ; \1 is the sum, \2 the register
        LDA \2
        \1
        NEXT1
        ENDM
        PLACE $80               ; ADD A,B
        WITH DOADD,BB
        PLACE $81               ; ADD A,C
        WITH DOADD,CC
        PLACE $82               ; ADD A,D
        WITH DOADD,DD
        PLACE $83               ; ADD A,E
        WITH DOADD,EE
        PLACE $84               ; ADD A,H
        WITH DOADD,HH
        PLACE $85               ; ADD A,L
        WITH DOADD,LL
        PLACE $87               ; ADD A,A
        WITH DOADD,AA
        PLACE $88               ; ADC A,B
        WITH DOADC,BB
        PLACE $89               ; ADC A,C
        WITH DOADC,CC
        PLACE $8A               ; ADC A,D
        WITH DOADC,DD
        PLACE $8B               ; ADC A,E
        WITH DOADC,EE
        PLACE $8C               ; ADC A,H
        WITH DOADC,HH
        PLACE $8D               ; ADC A,L
        WITH DOADC,LL
        PLACE $8F               ; ADC A,A
        WITH DOADC,AA
        PLACE $90               ; SUB B
        WITH DOSUB,BB
        PLACE $91               ; SUB C
        WITH DOSUB,CC
        PLACE $92               ; SUB D
        WITH DOSUB,DD
        PLACE $93               ; SUB E
        WITH DOSUB,EE
        PLACE $94               ; SUB H
        WITH DOSUB,HH
        PLACE $95               ; SUB L
        WITH DOSUB,LL
        PLACE $97               ; SUB A
        WITH DOSUB,AA
        PLACE $98               ; SBC A,B
        WITH DOSBC,BB
        PLACE $99               ; SBC A,C
        WITH DOSBC,CC
        PLACE $9A               ; SBC A,D
        WITH DOSBC,DD
        PLACE $9B               ; SBC A,E
        WITH DOSBC,EE
        PLACE $9C               ; SBC A,H
        WITH DOSBC,HH
        PLACE $9D               ; SBC A,L
        WITH DOSBC,LL
        PLACE $9F               ; SBC A,A
        WITH DOSBC,AA
        PLACE $A0               ; AND B
        WITH DOAND,BB
        PLACE $A1               ; AND C
        WITH DOAND,CC
        PLACE $A2               ; AND D
        WITH DOAND,DD
        PLACE $A3               ; AND E
        WITH DOAND,EE
        PLACE $A4               ; AND H
        WITH DOAND,HH
        PLACE $A5               ; AND L
        WITH DOAND,LL
; OR A and AND A only look at A, and XOR A clears it: they are worth their own lines
        PLACE $A7               ; AND A
        LDA AA
        ANSWER K_AND
        NEXT1
        PLACE $A8               ; XOR B
        WITH DOXOR,BB
        PLACE $A9               ; XOR C
        WITH DOXOR,CC
        PLACE $AA               ; XOR D
        WITH DOXOR,DD
        PLACE $AB               ; XOR E
        WITH DOXOR,EE
        PLACE $AC               ; XOR H
        WITH DOXOR,HH
        PLACE $AD               ; XOR L
        WITH DOXOR,LL
        PLACE $AF               ; XOR A
        LDA #0
        STA AA
        ANSWER K_LOG
        NEXT1
        PLACE $B0               ; OR B
        WITH DOOR,BB
        PLACE $B1               ; OR C
        WITH DOOR,CC
        PLACE $B2               ; OR D
        WITH DOOR,DD
        PLACE $B3               ; OR E
        WITH DOOR,EE
        PLACE $B4               ; OR H
        WITH DOOR,HH
        PLACE $B5               ; OR L
        WITH DOOR,LL
        PLACE $B7               ; OR A
        LDA AA
        ANSWER K_LOG
        NEXT1
        PLACE $B8               ; CP B
        WITH DOCP,BB
        PLACE $B9               ; CP C
        WITH DOCP,CC
        PLACE $BA               ; CP D
        WITH DOCP,DD
        PLACE $BB               ; CP E
        WITH DOCP,EE
        PLACE $BC               ; CP H
        WITH DOCP,HH
        PLACE $BD               ; CP L
        WITH DOCP,LL
        PLACE $BF               ; CP A
        WITH DOCP,AA
; with the byte at the address in H and L
        PLACE $86               ; ADD A,(HL)
        LDA LL+
        LMPA
        DOADD
        NEXT1
        PLACE $8E               ; ADC A,(HL)
        LDA LL+
        LMPA
        DOADC
        NEXT1
        PLACE $96               ; SUB (HL)
        LDA LL+
        LMPA
        DOSUB
        NEXT1
        PLACE $9E               ; SBC A,(HL)
        LDA LL+
        LMPA
        DOSBC
        NEXT1
        PLACE $A6               ; AND (HL)
        LDA LL+
        LMPA
        DOAND
        NEXT1
        PLACE $AE               ; XOR (HL)
        LDA LL+
        LMPA
        DOXOR
        NEXT1
        PLACE $B6               ; OR (HL)
        LDA LL+
        LMPA
        DOOR
        NEXT1
        PLACE $BE               ; CP (HL)
        LDA LL+
        LMPA
        DOCP
        NEXT1
; with the byte after the code. (The names are for half of IX: with that in A it is the same from there on)
        PLACE $C6               ; ADD A,n
        LDA M+
ADD2:   DOADD
        NEXT 2
        PLACE $CE               ; ADC A,n
        LDA M+
ADC2:   DOADC
        NEXT 2
        PLACE $D6               ; SUB n
        LDA M+
SUB2:   DOSUB
        NEXT 2
        PLACE $DE               ; SBC A,n
        LDA M+
SBC2:   DOSBC
        NEXT 2
        PLACE $E6               ; AND n
        LDA M+
AND2:   DOAND
        NEXT 2
        PLACE $EE               ; XOR n
        LDA M+
XOR2:   DOXOR
        NEXT 2
        PLACE $F6               ; OR n
        LDA M+
OR2:    DOOR
        NEXT 2
        PLACE $FE               ; CP n
        LDA M+
CP2:    DOCP
        NEXT 2
; ---- INC and DEC: one more, one less. The carry is left alone
        MACRO INR
        INC \1
        STA ZR+
        STI #K_INC
        NEXT1
        ENDM
        MACRO DCR
        DEC \1
        STA ZR+
        STI #K_DEC
        NEXT1
        ENDM
        PLACE $04               ; INC B
        INR BB
        PLACE $0C               ; INC C
        INR CC
        PLACE $14               ; INC D
        INR DD
        PLACE $1C               ; INC E
        INR EE
        PLACE $24               ; INC H
        INR HH
        PLACE $2C               ; INC L
        INR LL
        PLACE $3C               ; INC A
        INR AA
        PLACE $05               ; DEC B
        DCR BB
        PLACE $0D               ; DEC C
        DCR CC
        PLACE $15               ; DEC D
        DCR DD
        PLACE $1D               ; DEC E
        DCR EE
        PLACE $25               ; DEC H
        DCR HH
        PLACE $2D               ; DEC L
        DCR LL
        PLACE $3D               ; DEC A
        DCR AA
; the byte at the address in H and L. INC M+ changes it where it is, so nothing has to be planted
        PLACE $34               ; INC (HL)
        ATPAIR LL
        INC M+
        STA ZR+
        STI #K_INC
        NEXT1
        PLACE $35               ; DEC (HL)
        ATPAIR LL
        DEC M+
        STA ZR+
        STI #K_DEC
        NEXT1
; ---- INC rr and DEC rr: a pair one more, one less. No flag changes. Only one time in 256 does the
;      high byte change
        PLACE $03               ; INC BC
        INC CC
        JNZ INCBC1
        INC BB
INCBC1: NEXT1
        PLACE $13               ; INC DE
        INC EE
        JNZ INCDE1
        INC DD
INCDE1: NEXT1
        PLACE $23               ; INC HL
        INC LL
        JNZ INCHL1
        INC HH
INCHL1: NEXT1
        PLACE $33               ; INC SP
        INC SPL
        JNZ INCSP1
        INC SPH
INCSP1: NEXT1
        MACRO LESS1             ; adding $FF leaves the carry on unless it borrowed. \2 is the next line
        LDA #$FF
        ADDS \1
        JC  \2
        ENDM
        PLACE $0B               ; DEC BC
        LESS1 CC,DECBC1
        DEC BB
DECBC1: NEXT1
        PLACE $1B               ; DEC DE
        LESS1 EE,DECDE1
        DEC DD
DECDE1: NEXT1
        PLACE $2B               ; DEC HL
        LESS1 LL,DECHL1
        DEC HH
DECHL1: NEXT1
        PLACE $3B               ; DEC SP
        LESS1 SPL,DECSP1
        DEC SPH
DECSP1: NEXT1
; ---- ADD HL,rr. S, Z and P/V stay. H is the carry out of bit 11. A sum's bit is the two numbers' bits and the carry
;      into it, all three XORed. So the carry into bit 4 of the high half is there in old H XOR the number XOR
;      new H: the first two are XORed now, and the third is put beside them, for whoever asks
        MACRO ADDHL
        LDA \2
        ADDS LL
        LDA \1
        XOR HH
        STA N1
        LDA \1
        ADCS HH
        STA N3
        SBB A
        STA CF
        LDA #K_HN
        ORS MK
        NEXT1
        ENDM
        PLACE $09               ; ADD HL,BC
        ADDHL BB,CC
        PLACE $19               ; ADD HL,DE
        ADDHL DD,EE
        PLACE $29               ; ADD HL,HL
        ADDHL HH,LL
        PLACE $39               ; ADD HL,SP
        ADDHL SPH,SPL
; ---- The four rotates of A that are one byte. S, Z and P/V stay. SHR A is this machine's own rotate: A
;      goes one bit to the right through the carry. ADD A and ADC A go to the left
        PLACE $07               ; RLCA: the top bit goes round to the bottom, and to the carry
        LDA AA
        ADD A
        LDA AA                  ; (this machine's carry stays as it is)
        ADC A
        STA AA
        SBB A
        STA CF
        NOHN
        NEXT1
        PLACE $0F               ; RRCA: the bottom bit goes round to the top, and to the carry
        LDA AA
        SHR A
        LDA AA
        SHR A
        STA AA
        SBB A
        STA CF
        NOHN
        NEXT1
        PLACE $17               ; RLA: to the left through the carry
        LDA CF
        ADD A                   ; this machine's carry = the Z80's
        LDA AA
        ADC A
        STA AA
        SBB A
        STA CF
        NOHN
        NEXT1
        PLACE $1F               ; RRA: to the right through the carry
        LDA CF
        ADD A
        LDA AA
        SHR A
        STA AA
        SBB A
        STA CF
        NOHN
        NEXT1
; ---- CPL, SCF and CCF
        PLACE $2F               ; CPL. H and N on
        LDA AA
        XOR #$FF
        STA AA
        STC N1,#$FF,#$EF         ; (the pair of numbers that says so)
        LDA #K_HN
        ORS MK
        NEXT1
        PLACE $37               ; SCF
        STC CF,#$FF
        NOHN
        NEXT1
        PLACE $3F               ; CCF. H is what the carry was
        LDA CF
        AND #$10
        STA N1
        STC N3,#0
        LDA CF
        XOR #$FF
        STA CF
        LDA #K_HN
        ORS MK
        NEXT1

; ============================================================
;  The flags, for the few that ask for all of them: PUSH AF, EX AF,AF' and DAA, and a jump on P/V.
;  The notes that these read are told at the top, under MK.
; ============================================================

; ---- TA, TN and TR = the number before the last sum, the number added or taken away, and the answer. After a sum of
;      8 bits the number before it is not kept. It is the answer less the number that was added, and less the
;      carry that was added too, or for a subtract the answer plus both
        LOOSE
TRIO:   LDA MK
        JNN TRIO4
        AND #$08
        JNZ TRIO1               ; INC and DEC: the number was 1
        LDA HX
        JMP TRIO2
        LOOSE
TRIO1:  LDA #1
TRIO2:  STA TN
        LDA ZR
        STA TR
        LDA MK
        ADD A
        ADD A                   ; this machine's carry = K_CIN
        LDA MK
        AND #$02
        JNZ TRIO3
        LDA ZR
        SBB TN
        STA TA
        RET TRIO
        LOOSE
TRIO3:  LDA ZR
        ADC TN
        STA TA
        RET TRIO
        LOOSE
TRIO4:  LDA M1                  ; 16 bits: the high halves are all here
        STA TA
        LDA HX
        STA TN
        LDA M3
        STA TR
        RET TRIO

; ---- P/V: A is 0 if it is off, and something else if it is on
        LOOSE
PV:     LDA MK
        AND #$FF-K_HN
        JZ  PV4
        JN  PV1
        AND #$40
        JNZ PV2                 ; a sum of 16 bits
        LDA MK
        AND #$08
        JNZ PV5
        LML ZR,#>PTAB           ; the parity of the answer
        LDA M+
        AND #4
        RET PV
        LOOSE
PV1:    AND #$10
        JNZ PV5
PV2:    CALL TRIO               ; an overflow. After an add: the answer's sign is not that of the number before, and
        LDA TA                  ;   not that of the number added
        XOR TR
        STA FW
        LDA MK
        AND #$02
        JNZ PV3
        LDA TN
        XOR TR
        AND FW
        AND #$80
        RET PV
        LOOSE
PV3:    LDA TN                  ; after a subtract: the two numbers' signs differ, and the answer's is not the first's
        XOR TA
        AND FW
        AND #$80
        RET PV
        LOOSE
PV4:    LDA HX                  ; as POP AF found it
        AND #$04
        RET PV
        LOOSE
PV5:    LDA MK
        AND #K_PV
        RET PV

; ---- H and N: A = $10 if H is on, and 2 more if N is, as the flags' byte has them
        LOOSE
HN:     LDA MK
        AND #K_HN
        JNZ HN3
        LDA MK
        JZ  HN5
        JN  HN1
        AND #$40
        JNZ HN1
        LDA MK
        AND #$12                ; no sum: MK has them as they are
        RET HN
        LOOSE
HN1:    CALL TRIO               ; the carry, or the borrow, into bit 4: the three bits XORed
        LDA TA
        XOR TN
        XOR TR
        AND #$10
        STA TR
        LDA MK
        AND #$02
        OR  TR
        RET HN
        LOOSE
HN3:    LDA N3
        XOR #$EF
        JNZ HN4
        LDA N1
        XOR #$FF
        JNZ HN4
        LDA #$12                ; CPL
        RET HN
        LOOSE
HN4:    LDA N1
        XOR N3
        AND #$10
        RET HN
        LOOSE
HN5:    LDA HX                  ; as POP AF found them
        AND #$12
        RET HN

; ---- A = the flags' byte. PUSH AF is all over some programs, so the plain cases are written out here: first, no sum.
;      PTAB has S, Z and P/V, and MK has H and N where the byte wants them. ADC takes the carry in as bit 0
        LOOSE
FLAGS:  LDA MK
        JN  FLAGS2
        JZ  FLAGS1
        AND #$68                ; H and N in N1 and N3, or a sum of 16 bits, or P/V in MK?
        JNZ FLAGS5
        LDA MK
        AND #$12
        STA WL
        LDA CF
        ADD A
        LML ZR,#>PTAB
        LDA M+
        ADC WL
        RET FLAGS
        LOOSE
FLAGS1: LDA CF                  ; as POP AF found them: HX is the byte
        ADD A
        LDA HX
        AND #$FE
        ADC #0
        RET FLAGS
;      a sum of 8 bits. TA is the number before it XOR the answer. Then TA XOR the other number has the carry into each bit: bit 4 is H.
;      The overflow is where the answer's sign is not that of the number before, TA, and
;      after an add not that of the other number either, and after a subtract it is
        LOOSE
FLAGS2: ADD A
        ADD A                   ; this machine's carry = K_CIN, and MK is two places up:
        STA TL
        AND #$C0                ; H and N in N1 and N3, or P/V in MK?
        JNZ FLAGS5
        LDA TL
        AND #$20
        JZ  FLAGS3
        STC HX,#1               ; INC and DEC: the number was 1
FLAGS3: LDA TL
        AND #$08
        JNZ FLAGS4
        LDA ZR
        SBB HX
        XOR ZR
        STA TA
        XOR HX
        AND #$10
        STA WL
        LDA HX
        XOR ZR
        JMP FLAGS6
        LOOSE
FLAGS4: LDA ZR
        ADC HX
        XOR ZR
        STA TA
        XOR HX
        AND #$10
        OR  #2                  ; N
        STA WL
        LDA HX
        XOR ZR
        XOR TA                  ; the other number XOR the one before
        JMP FLAGS6
        LOOSE
FLAGS6: AND TA
        ADD A                   ; the overflow, from bit 7 to bit 2
        SBB A
        AND #4
        ORS WL
        LDA CF
        ADD A
        LML ZR,#>PTAB
        LDA M+
        AND #$C0                ; S and Z
        ADC WL
        RET FLAGS
;      and all that is left, the long way
        LOOSE
FLAGS5: CALL HN
        STA WL
        LDA MK
        AND #$FF-K_HN
        JZ  FLAGS8
        CALL PV
        JZ  FLAGS7
        LDA #4
FLAGS7: STA TR
        LML ZR,#>PTAB
        LDA M+
        AND #$C0
        OR  TR
FLAGS9: ORS WL
        LDA CF
        AND #1
        OR  WL
        RET FLAGS
        LOOSE
FLAGS8: LDA HX
        AND #$EC
        JMP FLAGS9

; ---- And back: the notes for the flags' byte in A. ZR is 0 for zero, and if not, has the sign. The rest is
;      looked up in HX, where the byte itself is
        LOOSE
SETF:   STA HX
        STC MK,#K_ODD
        SHR A
        SBB A
        STA CF
        LDA HX
        AND #$40
        XOR #$40
        JZ  SETF1
        LDA HX
        AND #$80
        OR  #1
SETF1:  STA ZR
        RET SETF

; ---- DAA makes A two decimal digits after a sum. The number for that is put together in VV: 6 if
;      the low digit is over 9 or H is on, and $60 if A is over $99 or the carry is on.
;      It is added, or taken away if N is on. P/V is the parity, and N stays
        PLACE $27               ; DAA
        CALL HN
        STA WL
        AND #$10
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
DAA4:   LDA AA
        STA TL
        LDA WL
        AND #$02
        JNZ DAA5
        LDA AA
        ADD VV
        JMP DAA6
        LOOSE
DAA5:   LDA AA
        SUB VV
        JMP DAA6
        LOOSE
DAA6:   STA AA
        STA ZR
        XOR TL
        XOR VV
        AND #$10                ; H
        OR  #K_LOG
        STA TL
        LDA WL
        AND #$02                ; and N
        OR  TL
        STA MK
        NEXT1

; ============================================================
;  Jumps
; ============================================================

; ---- JP, and JP on a flag. The flag comes first: if it does not jump, its address is never read
        PLACE $C3               ; JP nn
JTAKE:  JUMPED 3
        WALKTO JNZ              ; (this always goes, but for a PCL of 0, and GO does that one. With JNZ it can hear who asks,
        JMP GO                  ;   and a program that waits for that may do it with a jump to itself)
        MACRO JPGO
        JUMPED 3
        WALKTO JMP
        ENDM
        PLACE $C2               ; JP NZ,nn
        LDA ZR
        JZ  JPNZ1
        JPGO
JPNZ1:  NEXT 3
        PLACE $CA               ; JP Z,nn
        LDA ZR
        JNZ JPZ1
        JPGO
JPZ1:   NEXT 3
        PLACE $D2               ; JP NC,nn
        LDA CF
        JNZ JPNC1
        JPGO
JPNC1:  NEXT 3
        PLACE $DA               ; JP C,nn
        LDA CF
        JZ  JPC1
        JPGO
JPC1:   NEXT 3
        PLACE $E2               ; JP PO,nn
        CALL PV
        JZ  JTAKE
        NEXT 3
        PLACE $EA               ; JP PE,nn
        CALL PV
        JNZ JTAKE
        NEXT 3
        PLACE $F2               ; JP P,nn
        SIGN JTAKE,JPP1
JPP1:   JNN JTAKE
        NEXT 3
        PLACE $FA               ; JP M,nn
        SIGN JPM2,JPM1
JPM1:   JN  JTAKE
JPM2:   NEXT 3
        PLACE $E9               ; JP (HL)
        JUMPED 3
        LDA HH
        STA PCH
        LDA LL
        LANDED
        STA PCL+                ; (MAR is on PCH)
        LMPD

; ---- JR and DJNZ: the byte after the code says how far, counted from the next instruction. 0 to $7F is on, and
;      $80 to $FF back. On: it is as if the instruction were that much longer. Back: adding $80 to $FF to PCL
;      is taking 128 to 1 away, and then there is no carry if it borrowed.
;      JR reads that byte with LDA M+, and PC still names its code: \1 is 2. The others look at a flag first, and NXA takes PC to the
;      byte: \1 is 1
        MACRO JRON
        ADD #\1
        ADDS PCL
        LANDEDJ
        LMPD JNC
        JMP NEXTC
        ENDM
        MACRO JRBACK
        ADD #\1
        JC  JR1                 ; (back by 1, or for JR by 2, is to where PC is, and then it is 0 or 1 on)
        ADDS PCL
        LANDEDJ
        LMP
        DISP JC
        JMP PREVC
        ENDM
        PLACE $18               ; JR
        JUMPEDM 3
        LDA M+
        JN  JR2
        ADD #2
JR1:    ADDS PCL
        LANDEDJ
        LMPD JNC
        JMP NEXTC
        LOOSE
JR2:    JRBACK 2
        PLACE $10               ; DJNZ
        JUMPED 3
        DEC BB
        JZ  JRNOT
        NXA PCL
        JN  JR3
        JRON 1
        LOOSE
JR3:    JRBACK 1
        MACRO JR                ; \1 is the flag's cell, and \2 the jump if it is not to go
        LDA \1
        \2 JRNOT
        JUMPED 3
        NXA PCL
        JN  JR3
        JRON 1
        ENDM
        PLACE $20               ; JR NZ
        JR  ZR,JZ
        PLACE $28               ; JR Z
        JR  ZR,JNZ
        PLACE $30               ; JR NC
        JR  CF,JNZ
        PLACE $38               ; JR C
        JR  CF,JZ
        LOOSE
JRNOT:  NEXT 2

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
        LOWBYTE
CALLT:  JUMPED 8
        SPDOWN CALL2
CALL2:  PUSHPC 3
        TAKE
        PLACE $C4               ; CALL NZ,nn
        LOWBYTE
        LDA ZR
        JNZ CALLT
        NEXT 3
        PLACE $CC               ; CALL Z,nn
        LOWBYTE
        LDA ZR
        JZ  CALLT
        NEXT 3
        PLACE $D4               ; CALL NC,nn
        LOWBYTE
        LDA CF
        JZ  CALLT
        NEXT 3
        PLACE $DC               ; CALL C,nn
        LOWBYTE
        LDA CF
        JNZ CALLT
        NEXT 3
        PLACE $E4               ; CALL PO,nn
        LOWBYTE
        CALL PV
        JZ  CALLT
        NEXT 3
        PLACE $EC               ; CALL PE,nn
        LOWBYTE
        CALL PV
        JNZ CALLT
        NEXT 3
        PLACE $F4               ; CALL P,nn
        LOWBYTE
        SIGN CALLT,CALLP1
CALLP1: JNN CALLT
        NEXT 3
        PLACE $FC               ; CALL M,nn
        LOWBYTE
        SIGN CALLM2,CALLM1
CALLM1: JN  CALLT
CALLM2: NEXT 3

; ---- RET: two bytes off the stack, to PC. The four that are used most have their own copy
        PLACE $C9               ; RET
RETT:   JUMPED 3
        LDA SPL+
        PULLLO PCL
        PULLHI PCH,RET2
RET2:   LANDEDR
        LDA PCL+
        LMPD
        PLACE $C0               ; RET NZ
        LDA ZR
        JZ  RNZ3
        JUMPED 3
        LDA SPL+
        PULLLO PCL
        PULLHI PCH,RNZ2
RNZ2:   LANDEDR
        LDA PCL+
        LMPD JMP
RNZ3:   NEXT1
        PLACE $C8               ; RET Z
        LDA ZR
        JNZ RZ3
        JUMPED 3
        LDA SPL+
        PULLLO PCL
        PULLHI PCH,RZ2
RZ2:    LANDEDR
        LDA PCL+
        LMPD JMP
RZ3:    NEXT1
        PLACE $D0               ; RET NC
        LDA CF
        JNZ RNC3
        JUMPED 3
        LDA SPL+
        PULLLO PCL
        PULLHI PCH,RNC2
RNC2:   LANDEDR
        LDA PCL+
        LMPD JMP
RNC3:   NEXT1
        PLACE $D8               ; RET C
        LDA CF
        JZ  RC3
        JUMPED 3
        LDA SPL+
        PULLLO PCL
        PULLHI PCH,RC2
RC2:    LANDEDR
        LDA PCL+
        LMPD JMP
RC3:    NEXT1
        PLACE $E0               ; RET PO
        CALL PV
        JZ  RETT
        NEXT1
        PLACE $E8               ; RET PE
        CALL PV
        JNZ RETT
        NEXT1
        PLACE $F0               ; RET P
        SIGN RETT,RP1
RP1:    JNN RETT
        NEXT1
        PLACE $F8               ; RET M
        SIGN RM2,RM1
RM1:    JN  RETT
RM2:    NEXT1

; ---- RST: a call of one byte, to address 0, 8, 16 and so on. RST 38 is at the top, with NOP
        MACRO RST
        LDA #\1
        STA TL
        JMP RSTGO
        ENDM
        PLACE $C7               ; RST 0
        RST $00
        PLACE $CF               ; RST 8
        RST $08
        PLACE $D7               ; RST 10
        RST $10
        PLACE $DF               ; RST 18
        RST $18
        PLACE $E7               ; RST 20
        RST $20
        PLACE $EF               ; RST 28
        RST $28
        PLACE $F7               ; RST 30
        RST $30
        LOOSE
RSTGO:  JUMPED 7
        SPDOWN RSTGO1
RSTGO1: PUSHPC 1
        LDA #0
        STA PCH
        LDA TL
        LANDED
        STA PCL+
        LMPD

; ============================================================
;  The stack
; ============================================================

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
        ENDM
        PLACE $C5               ; PUSH BC
        SPDOWN PUSHBC1
PUSHBC1:
        PUT BB,CC
        NEXT1
        PLACE $D5               ; PUSH DE
        SPDOWN PUSHDE1
PUSHDE1:
        PUT DD,EE
        NEXT1
        PLACE $E5               ; PUSH HL
        SPDOWN PUSHHL1
PUSHHL1:
        PUT HH,LL
        NEXT1
        PLACE $F5               ; PUSH AF
        CALL FLAGS
        STA TL
        SPDOWN PUSHAF1
PUSHAF1:
        PUT AA,TL
        NEXT1

; ---- POP: two bytes off the stack, to a pair
        PLACE $C1               ; POP BC
        LDA SPL+
        PULLLO CC
        PULLHI BB,POPBC2
POPBC2: NEXT1
        PLACE $D1               ; POP DE
        LDA SPL+
        PULLLO EE
        PULLHI DD,POPDE2
POPDE2: NEXT1
        PLACE $E1               ; POP HL
        LDA SPL+
        PULLLO LL
        PULLHI HH,POPHL2
POPHL2: NEXT1
        PLACE $F1               ; POP AF
        LDA SPL+
        PULLLO TL
        PULLHI AA,POPAF2
POPAF2: LDA TL
        CALL SETF
        NEXT1

; ---- EX (SP),HL: H and L change places with the two bytes on top of the stack
        PLACE $E3               ; EX (SP),HL
        LDA SPL+
        LMPA
        STA TL                  ; what L will be
        ATPAIR SPL
        INM
        LDA M+
        STA VV                  ; and H
        PUT HH,LL
        LDA TL
        STA LL
        LDA VV
        STA HH
        NEXT1
        PLACE $F9               ; LD SP,HL
        LDA LL
        STA SPL
        LDA HH
        STA SPH
        NEXT1

; ---- IN A,(n), OUT (n),A, DI, EI and HALT are different in every computer
        INCLUDE ports.asm

; ---- What every handler's NEXT jumps to when PC went into the next page, or into the one before, and how start-up
;      goes to the first instruction of all
        LOOSE
NEXTC:  INC PCH
        LML PCL
        LMH A
        DISP
        LOOSE
PREVC:  DEC PCH
        LML PCL
        LMH A
        DISP
        LOOSE
GO:     LDA PCL+
        LMPD

; ---- The next instruction after one of two, three or four bytes, for the handlers that have no room for their own copy
        LOOSE
NX2:    NEXT 2
        LOOSE
NX3:    NEXT 3
        LOOSE
NX4:    NEXT 4

; ============================================================
;  The prefixes. See 4 and 5 at the top: the second byte of the code makes the address of a place, and RET goes there.
;  MAR is on that byte when the prefix's handler starts, for DISP leaves it so
; ============================================================
        PLACE $CB               ; $CB
        LDA M+
        STA JL
        AND #7
        XOR #$27
        STA JH
        RET J
        PLACE $ED               ; $ED
        LDA M+
        STA JL
        AND #7
        XOR #$2F
        STA JH
        RET J
        PLACE $DD               ; $DD: IX
        LDA M+
        STA JL
        STC XP,#IXL
        AND #7
        XOR #$37
        STA JH
        RET J
        PLACE $FD               ; $FD: IY
        LDA M+
        STA JL
        STC XP,#IYL
        AND #7
        XOR #$37
        STA JH
        RET J
; ============================================================
;  After $CB: shifts, and single bits. 8 registers and 32 things to do.
;  With a register every one of them fits into the 8 bytes of its place, but for the end, which they share
; ============================================================

; ---- The eight shifts. Each leaves the bit that fell out in this machine's carry, and ends at SHIFTED
        MACRO DORLC             ; round to the left. (LDA leaves the carry alone)
        LDA \1
        ADD A
        LDA \1
        ADC A
        ENDM
        MACRO DORRC             ; round to the right
        LDA \1
        SHR A
        LDA \1
        SHR A
        ENDM
        MACRO DORL              ; to the left through the carry
        LDA CF
        ADD A
        LDA \1
        ADC A
        ENDM
        MACRO DORR              ; to the right through it
        LDA CF
        ADD A
        LDA \1
        SHR A
        ENDM
        MACRO DOSLA             ; to the left, and a 0 comes in
        LDA \1
        ADD A
        ENDM
        MACRO DOSRA             ; to the right, and the sign stays
        LDA \1
        ADD A
        LDA \1
        SHR A
        ENDM
        MACRO DOSLL             ; to the left, and a 1 comes in. Zilog does not say so, but the chip does it
        LDA \1
        ADD A
        OR  #1
        ENDM
        MACRO DOSRL             ; to the right, and a 0 comes in
        SUB A                   ; (no carry)
        LDA \1
        SHR A
        ENDM
        MACRO SHIFT             ; \1 is the shift, \2 the register
        \1 \2
        STA \2
        JMP SHIFTED
        ENDM
        MACRO SHIFTM            ; for the byte at the address in H and L. \1 is the shift
        STC R_ROT,#>STOREHL,#<STOREHL
        JMP \1
        ENDM
        PLACE $CB,$00           ; RLC B
        SHIFT DORLC,BB
        PLACE $CB,$01           ; RLC C
        SHIFT DORLC,CC
        PLACE $CB,$02           ; RLC D
        SHIFT DORLC,DD
        PLACE $CB,$03           ; RLC E
        SHIFT DORLC,EE
        PLACE $CB,$04           ; RLC H
        SHIFT DORLC,HH
        PLACE $CB,$05           ; RLC L
        SHIFT DORLC,LL
        PLACE $CB,$06           ; RLC (HL)
        SHIFTM RLCHL
        PLACE $CB,$07           ; RLC A
        SHIFT DORLC,AA
        PLACE $CB,$08           ; RRC B
        SHIFT DORRC,BB
        PLACE $CB,$09           ; RRC C
        SHIFT DORRC,CC
        PLACE $CB,$0A           ; RRC D
        SHIFT DORRC,DD
        PLACE $CB,$0B           ; RRC E
        SHIFT DORRC,EE
        PLACE $CB,$0C           ; RRC H
        SHIFT DORRC,HH
        PLACE $CB,$0D           ; RRC L
        SHIFT DORRC,LL
        PLACE $CB,$0E           ; RRC (HL)
        SHIFTM RRCHL
        PLACE $CB,$0F           ; RRC A
        SHIFT DORRC,AA
        PLACE $CB,$10           ; RL B
        SHIFT DORL,BB
        PLACE $CB,$11           ; RL C
        SHIFT DORL,CC
        PLACE $CB,$12           ; RL D
        SHIFT DORL,DD
        PLACE $CB,$13           ; RL E
        SHIFT DORL,EE
        PLACE $CB,$14           ; RL H
        SHIFT DORL,HH
        PLACE $CB,$15           ; RL L
        SHIFT DORL,LL
        PLACE $CB,$16           ; RL (HL)
        SHIFTM RLHL
        PLACE $CB,$17           ; RL A
        SHIFT DORL,AA
        PLACE $CB,$18           ; RR B
        SHIFT DORR,BB
        PLACE $CB,$19           ; RR C
        SHIFT DORR,CC
        PLACE $CB,$1A           ; RR D
        SHIFT DORR,DD
        PLACE $CB,$1B           ; RR E
        SHIFT DORR,EE
        PLACE $CB,$1C           ; RR H
        SHIFT DORR,HH
        PLACE $CB,$1D           ; RR L
        SHIFT DORR,LL
        PLACE $CB,$1E           ; RR (HL)
        SHIFTM RRHL
        PLACE $CB,$1F           ; RR A
        SHIFT DORR,AA
        PLACE $CB,$20           ; SLA B
        SHIFT DOSLA,BB
        PLACE $CB,$21           ; SLA C
        SHIFT DOSLA,CC
        PLACE $CB,$22           ; SLA D
        SHIFT DOSLA,DD
        PLACE $CB,$23           ; SLA E
        SHIFT DOSLA,EE
        PLACE $CB,$24           ; SLA H
        SHIFT DOSLA,HH
        PLACE $CB,$25           ; SLA L
        SHIFT DOSLA,LL
        PLACE $CB,$26           ; SLA (HL)
        SHIFTM SLAHL
        PLACE $CB,$27           ; SLA A
        SHIFT DOSLA,AA
        PLACE $CB,$28           ; SRA B
        SHIFT DOSRA,BB
        PLACE $CB,$29           ; SRA C
        SHIFT DOSRA,CC
        PLACE $CB,$2A           ; SRA D
        SHIFT DOSRA,DD
        PLACE $CB,$2B           ; SRA E
        SHIFT DOSRA,EE
        PLACE $CB,$2C           ; SRA H
        SHIFT DOSRA,HH
        PLACE $CB,$2D           ; SRA L
        SHIFT DOSRA,LL
        PLACE $CB,$2E           ; SRA (HL)
        SHIFTM SRAHL
        PLACE $CB,$2F           ; SRA A
        SHIFT DOSRA,AA
        PLACE $CB,$30           ; SLL B
        SHIFT DOSLL,BB
        PLACE $CB,$31           ; SLL C
        SHIFT DOSLL,CC
        PLACE $CB,$32           ; SLL D
        SHIFT DOSLL,DD
        PLACE $CB,$33           ; SLL E
        SHIFT DOSLL,EE
        PLACE $CB,$34           ; SLL H
        SHIFT DOSLL,HH
        PLACE $CB,$35           ; SLL L
        SHIFT DOSLL,LL
        PLACE $CB,$36           ; SLL (HL)
        SHIFTM SLLHL
        PLACE $CB,$37           ; SLL A
        SHIFT DOSLL,AA
        PLACE $CB,$38           ; SRL B
        SHIFT DOSRL,BB
        PLACE $CB,$39           ; SRL C
        SHIFT DOSRL,CC
        PLACE $CB,$3A           ; SRL D
        SHIFT DOSRL,DD
        PLACE $CB,$3B           ; SRL E
        SHIFT DOSRL,EE
        PLACE $CB,$3C           ; SRL H
        SHIFT DOSRL,HH
        PLACE $CB,$3D           ; SRL L
        SHIFT DOSRL,LL
        PLACE $CB,$3E           ; SRL (HL)
        SHIFTM SRLHL
        PLACE $CB,$3F           ; SRL A
        SHIFT DOSRL,AA
; the end of them all: the flags
        LOOSE
SHIFTED:STA ZR+
        STI #K_LOG
        SBB A
        STA CF
        NEXT 2
; a byte in memory. The one at H and L is fetched to VV here. DDCB, below, has its own in VV already, and comes in at the second
; label. Where the answer goes is in R_ROT
        LOOSE
RLCHL:  LDA LL+
        LMPA
        STA VV
RLCV:   DORLC VV
        RET ROT
        LOOSE
RRCHL:  LDA LL+
        LMPA
        STA VV
RRCV:   DORRC VV
        RET ROT
        LOOSE
RLHL:   LDA LL+
        LMPA
        STA VV
RLV:    DORL VV
        RET ROT
        LOOSE
RRHL:   LDA LL+
        LMPA
        STA VV
RRV:    DORR VV
        RET ROT
        LOOSE
SLAHL:  LDA LL+
        LMPA
        STA VV
SLAV:   DOSLA VV
        RET ROT
        LOOSE
SRAHL:  LDA LL+
        LMPA
        STA VV
SRAV:   DOSRA VV
        RET ROT
        LOOSE
SLLHL:  LDA LL+
        LMPA
        STA VV
SLLV:   DOSLL VV
        RET ROT
        LOOSE
SRLHL:  LDA LL+
        LMPA
        STA VV
SRLV:   DOSRL VV
        RET ROT
        LOOSE
STOREHL:
        STA WL
        SBB A
        STA CF
        LDA WL
        STA ZR+
        STI #K_LOG
        PLANT HH,LL
        LDA WL
        ATPLANT LL
        STA M+
        NEXT 2
; ---- BIT: Z is on if the bit is off. (S and P/V the manual calls unknown. Here, as on the chip, S is bit 7 if it is that which
;      was looked at, and P/V is as Z)
        MACRO BITR              ; \1 is the bit's number as a mask, \2 the register
        LDA \2
        AND #\1
        JMP BITTED
        ENDM
        MACRO BITM
        ATPAIR LL
        LDA #\1
        AND M+
        JMP BITTED
        ENDM
        PLACE $CB,$40           ; BIT 0,B
        BITR $01,BB
        PLACE $CB,$41           ; BIT 0,C
        BITR $01,CC
        PLACE $CB,$42           ; BIT 0,D
        BITR $01,DD
        PLACE $CB,$43           ; BIT 0,E
        BITR $01,EE
        PLACE $CB,$44           ; BIT 0,H
        BITR $01,HH
        PLACE $CB,$45           ; BIT 0,L
        BITR $01,LL
        PLACE $CB,$46           ; BIT 0,(HL)
        BITM $01
        PLACE $CB,$47           ; BIT 0,A
        BITR $01,AA
        PLACE $CB,$48           ; BIT 1,B
        BITR $02,BB
        PLACE $CB,$49           ; BIT 1,C
        BITR $02,CC
        PLACE $CB,$4A           ; BIT 1,D
        BITR $02,DD
        PLACE $CB,$4B           ; BIT 1,E
        BITR $02,EE
        PLACE $CB,$4C           ; BIT 1,H
        BITR $02,HH
        PLACE $CB,$4D           ; BIT 1,L
        BITR $02,LL
        PLACE $CB,$4E           ; BIT 1,(HL)
        BITM $02
        PLACE $CB,$4F           ; BIT 1,A
        BITR $02,AA
        PLACE $CB,$50           ; BIT 2,B
        BITR $04,BB
        PLACE $CB,$51           ; BIT 2,C
        BITR $04,CC
        PLACE $CB,$52           ; BIT 2,D
        BITR $04,DD
        PLACE $CB,$53           ; BIT 2,E
        BITR $04,EE
        PLACE $CB,$54           ; BIT 2,H
        BITR $04,HH
        PLACE $CB,$55           ; BIT 2,L
        BITR $04,LL
        PLACE $CB,$56           ; BIT 2,(HL)
        BITM $04
        PLACE $CB,$57           ; BIT 2,A
        BITR $04,AA
        PLACE $CB,$58           ; BIT 3,B
        BITR $08,BB
        PLACE $CB,$59           ; BIT 3,C
        BITR $08,CC
        PLACE $CB,$5A           ; BIT 3,D
        BITR $08,DD
        PLACE $CB,$5B           ; BIT 3,E
        BITR $08,EE
        PLACE $CB,$5C           ; BIT 3,H
        BITR $08,HH
        PLACE $CB,$5D           ; BIT 3,L
        BITR $08,LL
        PLACE $CB,$5E           ; BIT 3,(HL)
        BITM $08
        PLACE $CB,$5F           ; BIT 3,A
        BITR $08,AA
        PLACE $CB,$60           ; BIT 4,B
        BITR $10,BB
        PLACE $CB,$61           ; BIT 4,C
        BITR $10,CC
        PLACE $CB,$62           ; BIT 4,D
        BITR $10,DD
        PLACE $CB,$63           ; BIT 4,E
        BITR $10,EE
        PLACE $CB,$64           ; BIT 4,H
        BITR $10,HH
        PLACE $CB,$65           ; BIT 4,L
        BITR $10,LL
        PLACE $CB,$66           ; BIT 4,(HL)
        BITM $10
        PLACE $CB,$67           ; BIT 4,A
        BITR $10,AA
        PLACE $CB,$68           ; BIT 5,B
        BITR $20,BB
        PLACE $CB,$69           ; BIT 5,C
        BITR $20,CC
        PLACE $CB,$6A           ; BIT 5,D
        BITR $20,DD
        PLACE $CB,$6B           ; BIT 5,E
        BITR $20,EE
        PLACE $CB,$6C           ; BIT 5,H
        BITR $20,HH
        PLACE $CB,$6D           ; BIT 5,L
        BITR $20,LL
        PLACE $CB,$6E           ; BIT 5,(HL)
        BITM $20
        PLACE $CB,$6F           ; BIT 5,A
        BITR $20,AA
        PLACE $CB,$70           ; BIT 6,B
        BITR $40,BB
        PLACE $CB,$71           ; BIT 6,C
        BITR $40,CC
        PLACE $CB,$72           ; BIT 6,D
        BITR $40,DD
        PLACE $CB,$73           ; BIT 6,E
        BITR $40,EE
        PLACE $CB,$74           ; BIT 6,H
        BITR $40,HH
        PLACE $CB,$75           ; BIT 6,L
        BITR $40,LL
        PLACE $CB,$76           ; BIT 6,(HL)
        BITM $40
        PLACE $CB,$77           ; BIT 6,A
        BITR $40,AA
        PLACE $CB,$78           ; BIT 7,B
        BITR $80,BB
        PLACE $CB,$79           ; BIT 7,C
        BITR $80,CC
        PLACE $CB,$7A           ; BIT 7,D
        BITR $80,DD
        PLACE $CB,$7B           ; BIT 7,E
        BITR $80,EE
        PLACE $CB,$7C           ; BIT 7,H
        BITR $80,HH
        PLACE $CB,$7D           ; BIT 7,L
        BITR $80,LL
        PLACE $CB,$7E           ; BIT 7,(HL)
        BITM $80
        PLACE $CB,$7F           ; BIT 7,A
        BITR $80,AA
        LOOSE
BITTED: STA ZR+
        STI #K_AND
        NEXT 2
; ---- RES and SET: a bit off, or on. No flag changes
        MACRO RESR              ; \1 is all the other bits
        LDA #\1
        AND \2
        STA \2
        JMP NX2
        ENDM
        MACRO RESM
        LDA #\1
        JMP RESHL
        ENDM
        PLACE $CB,$80           ; RES 0,B
        RESR $FE,BB
        PLACE $CB,$81           ; RES 0,C
        RESR $FE,CC
        PLACE $CB,$82           ; RES 0,D
        RESR $FE,DD
        PLACE $CB,$83           ; RES 0,E
        RESR $FE,EE
        PLACE $CB,$84           ; RES 0,H
        RESR $FE,HH
        PLACE $CB,$85           ; RES 0,L
        RESR $FE,LL
        PLACE $CB,$86           ; RES 0,(HL)
        RESM $FE
        PLACE $CB,$87           ; RES 0,A
        RESR $FE,AA
        PLACE $CB,$88           ; RES 1,B
        RESR $FD,BB
        PLACE $CB,$89           ; RES 1,C
        RESR $FD,CC
        PLACE $CB,$8A           ; RES 1,D
        RESR $FD,DD
        PLACE $CB,$8B           ; RES 1,E
        RESR $FD,EE
        PLACE $CB,$8C           ; RES 1,H
        RESR $FD,HH
        PLACE $CB,$8D           ; RES 1,L
        RESR $FD,LL
        PLACE $CB,$8E           ; RES 1,(HL)
        RESM $FD
        PLACE $CB,$8F           ; RES 1,A
        RESR $FD,AA
        PLACE $CB,$90           ; RES 2,B
        RESR $FB,BB
        PLACE $CB,$91           ; RES 2,C
        RESR $FB,CC
        PLACE $CB,$92           ; RES 2,D
        RESR $FB,DD
        PLACE $CB,$93           ; RES 2,E
        RESR $FB,EE
        PLACE $CB,$94           ; RES 2,H
        RESR $FB,HH
        PLACE $CB,$95           ; RES 2,L
        RESR $FB,LL
        PLACE $CB,$96           ; RES 2,(HL)
        RESM $FB
        PLACE $CB,$97           ; RES 2,A
        RESR $FB,AA
        PLACE $CB,$98           ; RES 3,B
        RESR $F7,BB
        PLACE $CB,$99           ; RES 3,C
        RESR $F7,CC
        PLACE $CB,$9A           ; RES 3,D
        RESR $F7,DD
        PLACE $CB,$9B           ; RES 3,E
        RESR $F7,EE
        PLACE $CB,$9C           ; RES 3,H
        RESR $F7,HH
        PLACE $CB,$9D           ; RES 3,L
        RESR $F7,LL
        PLACE $CB,$9E           ; RES 3,(HL)
        RESM $F7
        PLACE $CB,$9F           ; RES 3,A
        RESR $F7,AA
        PLACE $CB,$A0           ; RES 4,B
        RESR $EF,BB
        PLACE $CB,$A1           ; RES 4,C
        RESR $EF,CC
        PLACE $CB,$A2           ; RES 4,D
        RESR $EF,DD
        PLACE $CB,$A3           ; RES 4,E
        RESR $EF,EE
        PLACE $CB,$A4           ; RES 4,H
        RESR $EF,HH
        PLACE $CB,$A5           ; RES 4,L
        RESR $EF,LL
        PLACE $CB,$A6           ; RES 4,(HL)
        RESM $EF
        PLACE $CB,$A7           ; RES 4,A
        RESR $EF,AA
        PLACE $CB,$A8           ; RES 5,B
        RESR $DF,BB
        PLACE $CB,$A9           ; RES 5,C
        RESR $DF,CC
        PLACE $CB,$AA           ; RES 5,D
        RESR $DF,DD
        PLACE $CB,$AB           ; RES 5,E
        RESR $DF,EE
        PLACE $CB,$AC           ; RES 5,H
        RESR $DF,HH
        PLACE $CB,$AD           ; RES 5,L
        RESR $DF,LL
        PLACE $CB,$AE           ; RES 5,(HL)
        RESM $DF
        PLACE $CB,$AF           ; RES 5,A
        RESR $DF,AA
        PLACE $CB,$B0           ; RES 6,B
        RESR $BF,BB
        PLACE $CB,$B1           ; RES 6,C
        RESR $BF,CC
        PLACE $CB,$B2           ; RES 6,D
        RESR $BF,DD
        PLACE $CB,$B3           ; RES 6,E
        RESR $BF,EE
        PLACE $CB,$B4           ; RES 6,H
        RESR $BF,HH
        PLACE $CB,$B5           ; RES 6,L
        RESR $BF,LL
        PLACE $CB,$B6           ; RES 6,(HL)
        RESM $BF
        PLACE $CB,$B7           ; RES 6,A
        RESR $BF,AA
        PLACE $CB,$B8           ; RES 7,B
        RESR $7F,BB
        PLACE $CB,$B9           ; RES 7,C
        RESR $7F,CC
        PLACE $CB,$BA           ; RES 7,D
        RESR $7F,DD
        PLACE $CB,$BB           ; RES 7,E
        RESR $7F,EE
        PLACE $CB,$BC           ; RES 7,H
        RESR $7F,HH
        PLACE $CB,$BD           ; RES 7,L
        RESR $7F,LL
        PLACE $CB,$BE           ; RES 7,(HL)
        RESM $7F
        PLACE $CB,$BF           ; RES 7,A
        RESR $7F,AA
        LOOSE
RESHL:  STA TL
        LDA LL+
        LMPA
        AND TL
        STA TL
        PLANT HH,LL
        LDA TL
        ATPLANT LL
        STA M+
        NEXT 2
        MACRO SETR
        LDA #\1
        ORS \2
        JMP NX2
        ENDM
        MACRO SETM              ; (ORS M+ changes a byte where it is)
        ATPAIR LL
        LDA #\1
        ORS M+
        JMP NX2
        ENDM
        PLACE $CB,$C0           ; SET 0,B
        SETR $01,BB
        PLACE $CB,$C1           ; SET 0,C
        SETR $01,CC
        PLACE $CB,$C2           ; SET 0,D
        SETR $01,DD
        PLACE $CB,$C3           ; SET 0,E
        SETR $01,EE
        PLACE $CB,$C4           ; SET 0,H
        SETR $01,HH
        PLACE $CB,$C5           ; SET 0,L
        SETR $01,LL
        PLACE $CB,$C6           ; SET 0,(HL)
        SETM $01
        PLACE $CB,$C7           ; SET 0,A
        SETR $01,AA
        PLACE $CB,$C8           ; SET 1,B
        SETR $02,BB
        PLACE $CB,$C9           ; SET 1,C
        SETR $02,CC
        PLACE $CB,$CA           ; SET 1,D
        SETR $02,DD
        PLACE $CB,$CB           ; SET 1,E
        SETR $02,EE
        PLACE $CB,$CC           ; SET 1,H
        SETR $02,HH
        PLACE $CB,$CD           ; SET 1,L
        SETR $02,LL
        PLACE $CB,$CE           ; SET 1,(HL)
        SETM $02
        PLACE $CB,$CF           ; SET 1,A
        SETR $02,AA
        PLACE $CB,$D0           ; SET 2,B
        SETR $04,BB
        PLACE $CB,$D1           ; SET 2,C
        SETR $04,CC
        PLACE $CB,$D2           ; SET 2,D
        SETR $04,DD
        PLACE $CB,$D3           ; SET 2,E
        SETR $04,EE
        PLACE $CB,$D4           ; SET 2,H
        SETR $04,HH
        PLACE $CB,$D5           ; SET 2,L
        SETR $04,LL
        PLACE $CB,$D6           ; SET 2,(HL)
        SETM $04
        PLACE $CB,$D7           ; SET 2,A
        SETR $04,AA
        PLACE $CB,$D8           ; SET 3,B
        SETR $08,BB
        PLACE $CB,$D9           ; SET 3,C
        SETR $08,CC
        PLACE $CB,$DA           ; SET 3,D
        SETR $08,DD
        PLACE $CB,$DB           ; SET 3,E
        SETR $08,EE
        PLACE $CB,$DC           ; SET 3,H
        SETR $08,HH
        PLACE $CB,$DD           ; SET 3,L
        SETR $08,LL
        PLACE $CB,$DE           ; SET 3,(HL)
        SETM $08
        PLACE $CB,$DF           ; SET 3,A
        SETR $08,AA
        PLACE $CB,$E0           ; SET 4,B
        SETR $10,BB
        PLACE $CB,$E1           ; SET 4,C
        SETR $10,CC
        PLACE $CB,$E2           ; SET 4,D
        SETR $10,DD
        PLACE $CB,$E3           ; SET 4,E
        SETR $10,EE
        PLACE $CB,$E4           ; SET 4,H
        SETR $10,HH
        PLACE $CB,$E5           ; SET 4,L
        SETR $10,LL
        PLACE $CB,$E6           ; SET 4,(HL)
        SETM $10
        PLACE $CB,$E7           ; SET 4,A
        SETR $10,AA
        PLACE $CB,$E8           ; SET 5,B
        SETR $20,BB
        PLACE $CB,$E9           ; SET 5,C
        SETR $20,CC
        PLACE $CB,$EA           ; SET 5,D
        SETR $20,DD
        PLACE $CB,$EB           ; SET 5,E
        SETR $20,EE
        PLACE $CB,$EC           ; SET 5,H
        SETR $20,HH
        PLACE $CB,$ED           ; SET 5,L
        SETR $20,LL
        PLACE $CB,$EE           ; SET 5,(HL)
        SETM $20
        PLACE $CB,$EF           ; SET 5,A
        SETR $20,AA
        PLACE $CB,$F0           ; SET 6,B
        SETR $40,BB
        PLACE $CB,$F1           ; SET 6,C
        SETR $40,CC
        PLACE $CB,$F2           ; SET 6,D
        SETR $40,DD
        PLACE $CB,$F3           ; SET 6,E
        SETR $40,EE
        PLACE $CB,$F4           ; SET 6,H
        SETR $40,HH
        PLACE $CB,$F5           ; SET 6,L
        SETR $40,LL
        PLACE $CB,$F6           ; SET 6,(HL)
        SETM $40
        PLACE $CB,$F7           ; SET 6,A
        SETR $40,AA
        PLACE $CB,$F8           ; SET 7,B
        SETR $80,BB
        PLACE $CB,$F9           ; SET 7,C
        SETR $80,CC
        PLACE $CB,$FA           ; SET 7,D
        SETR $80,DD
        PLACE $CB,$FB           ; SET 7,E
        SETR $80,EE
        PLACE $CB,$FC           ; SET 7,H
        SETR $80,HH
        PLACE $CB,$FD           ; SET 7,L
        SETR $80,LL
        PLACE $CB,$FE           ; SET 7,(HL)
        SETM $80
        PLACE $CB,$FF           ; SET 7,A
        SETR $80,AA
; ============================================================
;  After $ED
; ============================================================

; ---- What has no instruction does nothing, for two bytes. From $80 up some are the ROM's own: calls to it
        IF SMALL                ; (in ROM bank 15 other code stands in all those places, so there such a code is a crash)
        ELSE
        OTHERS $ED,$00,$FF,NX2
        ENDIF

; ---- ADC HL,rr and SBC HL,rr. Here all the flags change, and tell of all 16 bits. M1, HX and M3 are H before, the
;      number's high half, and H after: from those come H and the overflow. ZR gets H, which has the sign.
;      If that is 0 and L is not, ZR gets a 1, for the answer is not 0
        MACRO ADCHL
        LDA CF
        ADD A
        LDA \2
        ADCS LL
        LDA HH
        STA M1
        LDA \1
        STA HX
        ADCS HH
        STA M3
        JMP ADCHL1
        ENDM
        MACRO SBCHL
        LDA CF
        ADD A
        LDA LL
        SBB \2
        STA LL
        LDA \1
        STA HX
        LDA HH
        STA M1
        SBB HX
        STA HH
        STA M3
        JMP SBCHL1
        ENDM
        PLACE $ED,$4A           ; ADC HL,BC
        ADCHL BB,CC
        PLACE $ED,$5A           ; ADC HL,DE
        ADCHL DD,EE
        PLACE $ED,$6A           ; ADC HL,HL
        ADCHL HH,LL
        PLACE $ED,$7A           ; ADC HL,SP
        ADCHL SPH,SPL
        PLACE $ED,$42           ; SBC HL,BC
        SBCHL BB,CC
        PLACE $ED,$52           ; SBC HL,DE
        SBCHL DD,EE
        PLACE $ED,$62           ; SBC HL,HL
        SBCHL HH,LL
        PLACE $ED,$72           ; SBC HL,SP
        SBCHL SPH,SPL
        LOOSE
ADCHL1: JNZ ADCHL2
        LDA LL
        JZ  ADCHL2
        LDA #1
ADCHL2: STA ZR+
        STI #K_ADC16
        SBB A
        STA CF
        NEXT 2
        LOOSE
SBCHL1: JNZ SBCHL2
        LDA LL
        JZ  SBCHL2
        LDA #1
SBCHL2: STA ZR+
        STI #K_SBC16
        SBB A
        STA CF
        NEXT 2
; ---- LD rr,(nn) and LD (nn),rr. (HL has a shorter one, with no prefix, and this one too)
        MACRO LDRRNN
        NXA PCL                 ; (the code after the prefix)
        NXA PCL                 ; the address's low half, and MAR is on the high one
        LMPA
        STA \2
        LDA PCL+                ; and the same again
        LMPA
        LMP
        INM
        LDA M+
        STA \1
        NEXT 2                  ; (PC is on the third byte of four)
        ENDM
        MACRO LDNNRR
        LDA \2
        ATPLANT TL
        STA M+
        LDA \1
        ATPLANT TL
        INM
        STA M+
        NEXT1
        ENDM
        PLACE $ED,$4B           ; LD BC,(nn)
        LDRRNN BB,CC
        PLACE $ED,$5B           ; LD DE,(nn)
        LDRRNN DD,EE
        PLACE $ED,$6B           ; LD HL,(nn)
        LDRRNN HH,LL
        PLACE $ED,$7B           ; LD SP,(nn)
        LDRRNN SPH,SPL
        PLACE $ED,$43           ; LD (nn),BC
        CALL PLANTNN2,STBCNN
        LOOSE
STBCNN: LDNNRR BB,CC
        PLACE $ED,$53           ; LD (nn),DE
        CALL PLANTNN2,STDENN
        LOOSE
STDENN: LDNNRR DD,EE
        PLACE $ED,$63           ; LD (nn),HL
        CALL PLANTNN2,STHLNN
        LOOSE
STHLNN: LDNNRR HH,LL
        PLACE $ED,$73           ; LD (nn),SP
        CALL PLANTNN2,STSPNN
        LOOSE
STSPNN: LDNNRR SPH,SPL
; the address that comes third and fourth: its low half to TL, and its high half planted
        LOOSE
PLANTNN2:
        NXA PCL
        NXA PCL
        STA TL
        NXA PCL                 ; (and PC is on the last byte)
        LML TL,#>SCR
        STA M+
        RET PLANTNN2
; ---- NEG: 0 less A. All its codes but the first are the chip's, and not in the manual
        PLACE $ED,$44           ; NEG
        LDA AA
        STA HX
        LDA #0
        SUB HX
        STA AA
        STA ZR+
        STI #K_SUB
        SBB A
        STA CF
        NEXT 2
        PLACE $ED,$4C           ; (NEG)
        JMP NEG1
        PLACE $ED,$54           ; (NEG)
        JMP NEG1
        PLACE $ED,$5C           ; (NEG)
        JMP NEG1
        PLACE $ED,$64           ; (NEG)
        JMP NEG1
        PLACE $ED,$6C           ; (NEG)
        JMP NEG1
        PLACE $ED,$74           ; (NEG)
        JMP NEG1
        PLACE $ED,$7C           ; (NEG)
        JMP NEG1
        LOOSE
NEG1:   LDA #$44
        STA JL
        STC JH,#$2B             ; the place of $44, which is $2B44
        RET J
; ---- RETN and RETI: with no interrupts, RET
        PLACE $ED,$45           ; RETN
        JMP RETT
        PLACE $ED,$4D           ; RETI
        JMP RETT
        PLACE $ED,$55           ; (RETN)
        JMP RETT
        PLACE $ED,$5D           ; (RETN)
        JMP RETT
        PLACE $ED,$65           ; (RETN)
        JMP RETT
        PLACE $ED,$6D           ; (RETN)
        JMP RETT
        PLACE $ED,$75           ; (RETN)
        JMP RETT
        PLACE $ED,$7D           ; (RETN)
        JMP RETT
; ---- IM: nothing. (OTHERS would do the same)
        PLACE $ED,$46           ; IM 0
        JMP NX2
        PLACE $ED,$56           ; IM 1
        JMP NX2
        PLACE $ED,$5E           ; IM 2
        JMP NX2
; ---- I and R. I keeps what it was given. R counts instructions on a Z80, and programs read it for a random number.
;      Here it moves on by an odd number whenever it is read, and by one while a key is waited for: so it is a person who shakes the dice
        PLACE $ED,$47           ; LD I,A
        LDA AA
        STA II
        JMP NX2
        PLACE $ED,$4F           ; LD R,A
        LDA AA
        STA RR
        STA RTOP
        NEXT 2
        PLACE $ED,$57           ; LD A,I
        LDA II
        JMP LDAI
        PLACE $ED,$5F           ; LD A,R
        LDA RTOP
        AND #$80
        STA TL
        LDA #37
        ADDS RR
        AND #$7F
        OR  TL
        JMP LDAI
        LOOSE
LDAI:   STA AA
        STA ZR+
        STI #K_P0               ; (P/V says whether interrupts are on)
        NEXT 2
; ---- RRD and RLD: the low digit of A and the two digits at the address in H and L go round, to the right or to the left
        PLACE $ED,$67           ; RRD
        LDA LL+
        LMPA
        STA TL                  ; the two digits
        AND #15
        STA WL                  ; the low one goes to A
        LDA AA
        ADD A
        ADD A
        ADD A
        ADD A
        STA VV                  ; A's to the top,
        LDA TL
        SHR A
        SHR A
        SHR A
        SHR A
        AND #15                 ;   and the top one down
        JMP RRD1
        PLACE $ED,$6F           ; RLD
        LDA LL+
        LMPA
        STA TL
        SHR A
        SHR A
        SHR A
        SHR A
        AND #15
        STA WL                  ; the top one goes to A
        LDA TL
        ADD A
        ADD A
        ADD A
        ADD A
        STA VV                  ; the low one goes up,
        LDA AA
        AND #15                 ;   and A's in under it
        JMP RRD1
        LOOSE
RRD1:   ORS VV
        PLANT HH,LL
        LDA VV
        ATPLANT LL
        STA M+
        LDA AA
        AND #$F0
        OR  WL
        STA AA
        STA ZR+
        STI #K_LOG
        NEXT 2
; ---- IN r,(C) sets the flags. OUT (C),r goes nowhere
        PLACE $ED,$40           ; IN B,(C)
        PORTBC
        STA BB
        JMP INC1
        PLACE $ED,$48           ; IN C,(C)
        PORTBC
        STA CC
        JMP INC1
        PLACE $ED,$50           ; IN D,(C)
        PORTBC
        STA DD
        JMP INC1
        PLACE $ED,$58           ; IN E,(C)
        PORTBC
        STA EE
        JMP INC1
        PLACE $ED,$60           ; IN H,(C)
        PORTBC
        STA HH
        JMP INC1
        PLACE $ED,$68           ; IN L,(C)
        PORTBC
        STA LL
        JMP INC1
        PLACE $ED,$70           ; IN F,(C): only the flags
        PORTBC
        JMP INC1
        PLACE $ED,$78           ; IN A,(C)
        PORTBC
        STA AA
        JMP INC1
        PLACE $ED,$41           ; OUT (C),B
        JMP NX2
        PLACE $ED,$49           ; OUT (C),C
        JMP NX2
        PLACE $ED,$51           ; OUT (C),D
        JMP NX2
        PLACE $ED,$59           ; OUT (C),E
        JMP NX2
        PLACE $ED,$61           ; OUT (C),H
        JMP NX2
        PLACE $ED,$69           ; OUT (C),L
        JMP NX2
        PLACE $ED,$71           ; OUT (C),0
        JMP NX2
        PLACE $ED,$79           ; OUT (C),A
        JMP NX2
        LOOSE
INC1:   STA ZR+
        STI #K_LOG
        NEXT 2
; ---- LDI and LDD: a byte from where HL points to where DE points, all three pairs move on, and BC is one less. H and
;      N are off, and P/V is on unless BC is 0 now. The carry, S and Z stay
        MACRO MOVE              ; the byte itself
        PLANT DD,EE
        LDA LL+
        LMPA
        ATPLANT EE
        STA M+
        ENDM
        PLACE $ED,$A0           ; LDI
        MOVE
        INC EE
        JNZ LDI1
        INC DD
LDI1:   INC LL
        JNZ LDI2
        INC HH
LDI2:   JMP LDID
        PLACE $ED,$A8           ; LDD
        MOVE
        LESS1 EE,LDD1
        DEC DD
LDD1:   LESS1 LL,LDD2
        DEC HH
LDD2:   JMP LDID
        LOOSE
LDID:   LESS1 CC,LDID1
        DEC BB
LDID1:  LDA MK
        AND #$FF-K_HN
        JZ  LDID3
        LDA CC
        OR  BB
        JZ  LDID2
        STC MK,#K_P0+K_PV
        NEXT 2
        LOOSE
LDID2:  STC MK,#K_P0
        NEXT 2
        LOOSE
LDID3:  LDA HX                  ; the flags are in HX, as POP AF found them: they are changed there
        AND #$C0
        STA HX
        STC MK,#K_ODD
        LDA CC
        OR  BB
        JZ  LDID4
        LDA #4
        ORS HX
LDID4:  NEXT 2
; ---- LDIR and LDDR: until BC is 0. A Z80 fetches the instruction again for every byte. Here it is fetched once, and there is a
;      loop inside: C bytes, and then 256 for each one in B. If C is 0, the first 256 are one of those
        MACRO COUNT             ; before the first
        LDA CC
        JNZ \1
        DEC BB
        ENDM
        PLACE $ED,$B0           ; LDIR
        COUNT LDIR1
LDIR1:  BLOCKED LDIRX
        MOVE
        INC EE
        JNZ LDIR2
        INC DD
LDIR2:  INC LL
        JNZ LDIR3
        INC HH
LDIR3:  DEC CC
        JNZ LDIR1
        LDA BB
        JZ  LDID1
        DEC BB
        JMP LDIR1
        PLACE $ED,$B8           ; LDDR
        COUNT LDDR1
LDDR1:  BLOCKED LDIRX
        MOVE
        LESS1 EE,LDDR2
        DEC DD
LDDR2:  LESS1 LL,LDDR3
        DEC HH
LDDR3:  DEC CC
        JNZ LDDR1
        LDA BB
        JZ  LDID1
        DEC BB
        JMP LDDR1
; ---- CPI and CPD: A is compared with the byte that HL points to, HL moves on, and BC is one less. The flags are as
;      after CP, but P/V is on unless BC is 0 now, and the carry stays
        MACRO SEE
        LDA LL+
        LMPA
        STA HX
        LDA AA+
        SUB M+
        STA M+
        ENDM
        PLACE $ED,$A1           ; CPI
        SEE
CPI1:   INC LL
        JNZ CPI2
        INC HH
CPI2:   JMP CPID
        PLACE $ED,$A9           ; CPD
        SEE
CPD1:   LESS1 LL,CPD2
        DEC HH
CPD2:   JMP CPID
        LOOSE
CPID:   LESS1 CC,CPID1
        DEC BB
CPID1:  LDA CC
        OR  BB
        JZ  CPID2
        STC MK,#K_CPI+K_PV
        NEXT 2
        LOOSE
CPID2:  STC MK,#K_CPI
        NEXT 2
; CPIR and CPDR: until it is found, or BC is 0. The last one is always done as CPI does it
        PLACE $ED,$B1           ; CPIR
CPIR1:  BLOCKED AGAIN
        SEE
        JZ  CPI1                ; found
        LDA CC
        XOR #1
        JNZ CPIR2
        LDA BB
        JZ  CPI1                ; this is the last
CPIR2:  LESS1 CC,CPIR3
        DEC BB
CPIR3:  INC LL
        JNZ CPIR1
        INC HH
        JMP CPIR1
        PLACE $ED,$B9           ; CPDR
CPDR1:  BLOCKED AGAIN
        SEE
        JZ  CPD1
        LDA CC
        XOR #1
        JNZ CPDR2
        LDA BB
        JZ  CPD1
CPDR2:  LESS1 CC,CPDR3
        DEC BB
CPDR3:  LESS1 LL,CPDR1
        DEC HH
        JMP CPDR1
; ---- INI, OUTI and their like: the ports are not there, but HL and B move all the same. Z is on if B is 0, and N is on
        MACRO PORTIN            ; a $FF comes in
        PLANT HH,LL
        LDA #$FF
        ATPLANT LL
        STA M+
        ENDM
        MACRO PORTED            ; B is one less, and the flags. \1 is where to go if it is not 0 and the instruction goes on
        DEC BB
        STA ZR+
        STI #K_LOG+2
        JNZ \1
        NEXT 2
        ENDM
        PLACE $ED,$A2           ; INI
INI1:   PORTIN
        INC LL
        JNZ INI2
        INC HH
INI2:   PORTED NX2
        PLACE $ED,$AA           ; IND
IND1:   PORTIN
        LESS1 LL,IND2
        DEC HH
IND2:   PORTED NX2
        PLACE $ED,$B2           ; INIR
INIR1:  PORTIN
        INC LL
        JNZ INIR2
        INC HH
INIR2:  PORTED INIR1
        PLACE $ED,$BA           ; INDR
INDR1:  PORTIN
        LESS1 LL,INDR2
        DEC HH
INDR2:  PORTED INDR1
        PLACE $ED,$A3           ; OUTI
OUTI1:  INC LL
        JNZ OUTI2
        INC HH
OUTI2:  PORTED NX2
        PLACE $ED,$AB           ; OUTD
OUTD1:  LESS1 LL,OUTD2
        DEC HH
OUTD2:  PORTED NX2
        PLACE $ED,$B3           ; OTIR
OTIR1:  INC LL
        JNZ OTIR2
        INC HH
OTIR2:  PORTED OTIR1
        PLACE $ED,$BB           ; OTDR
OTDR1:  LESS1 LL,OTDR2
        DEC HH
OTDR2:  PORTED OTDR1

; ============================================================
;  After $DD and $FD: IX and IY. XP says which, and TL is free
; ============================================================

; ---- Codes that have nothing to do with H and L are as if the prefix were not there: it is an instruction of one byte that does nothing
        OTHERS $DD,$00,$FF,XYNONE
        LOOSE
XYNONE: NEXT1
; ---- A = the byte at IX + d, where d is the byte after the code: 0 to $7F is on, $80 to $FF back.
;      As with JR, it is seldom that the high half changes: then XYGET2 or XYGET4 makes the address the long way
        LOOSE
XYGET:  ATCODE2
        LDA M+
        JN  XYGET3
        ATXYL
        ADD M+
        JC  XYGET2
        LMPA                    ; (MAR is on the high half)
        RET XYGET
        LOOSE
XYGET2: STA TL
        ATXYH
        LDA M+
        ADD #1
XYGET5: LML TL
        LMH A
        LDA M+
        RET XYGET
        LOOSE
XYGET3: ATXYL
        ADD M+
        JNC XYGET4
        LMPA
        RET XYGET
        LOOSE
XYGET4: STA TL
        ATXYH
        LDA M+
        SUB #1
        JMP XYGET5
; the same address, but to store at: its low half is in TL, and its high half planted
        LOOSE
XYPLANT:ATCODE2
        LDA M+
        JN  XYPLANT2
        ATXYL
        ADD M+
        STA TL
        ATXYH
        LDA #0
        ADC M+
        LML TL,#>SCR
        STA M+
        RET XYPLANT
        LOOSE
XYPLANT2:ATXYL
        ADD M+
        STA TL
        ATXYH
        LDA #$FF
        ADC M+
        LML TL,#>SCR
        STA M+
        RET XYPLANT
; ---- LD r,(IX+d) and LD (IX+d),r
        PLACE $DD,$46           ; LD B,(IX+d)
        CALL XYGET,LDXYB
        LOOSE
LDXYB:  STA BB
        NEXT 3
        PLACE $DD,$4E           ; LD C,(IX+d)
        CALL XYGET,LDXYC
        LOOSE
LDXYC:  STA CC
        NEXT 3
        PLACE $DD,$56           ; LD D,(IX+d)
        CALL XYGET,LDXYD
        LOOSE
LDXYD:  STA DD
        NEXT 3
        PLACE $DD,$5E           ; LD E,(IX+d)
        CALL XYGET,LDXYE
        LOOSE
LDXYE:  STA EE
        NEXT 3
        PLACE $DD,$66           ; LD H,(IX+d)
        CALL XYGET,LDXYH
        LOOSE
LDXYH:  STA HH
        NEXT 3
        PLACE $DD,$6E           ; LD L,(IX+d)
        CALL XYGET,LDXYL
        LOOSE
LDXYL:  STA LL
        NEXT 3
        PLACE $DD,$7E           ; LD A,(IX+d)
        CALL XYGET,LDXYA
        LOOSE
LDXYA:  STA AA
        NEXT 3
        PLACE $DD,$70           ; LD (IX+d),B
        CALL XYPLANT,STXYB
        LOOSE
STXYB:  LDA BB
        ATPLANT TL
        STA M+
        NEXT 3
        PLACE $DD,$71           ; LD (IX+d),C
        CALL XYPLANT,STXYC
        LOOSE
STXYC:  LDA CC
        ATPLANT TL
        STA M+
        NEXT 3
        PLACE $DD,$72           ; LD (IX+d),D
        CALL XYPLANT,STXYD
        LOOSE
STXYD:  LDA DD
        ATPLANT TL
        STA M+
        NEXT 3
        PLACE $DD,$73           ; LD (IX+d),E
        CALL XYPLANT,STXYE
        LOOSE
STXYE:  LDA EE
        ATPLANT TL
        STA M+
        NEXT 3
        PLACE $DD,$74           ; LD (IX+d),H
        CALL XYPLANT,STXYH
        LOOSE
STXYH:  LDA HH
        ATPLANT TL
        STA M+
        NEXT 3
        PLACE $DD,$75           ; LD (IX+d),L
        CALL XYPLANT,STXYL
        LOOSE
STXYL:  LDA LL
        ATPLANT TL
        STA M+
        NEXT 3
        PLACE $DD,$77           ; LD (IX+d),A
        CALL XYPLANT,STXYA
        LOOSE
STXYA:  LDA AA
        ATPLANT TL
        STA M+
        NEXT 3
        PLACE $DD,$36           ; LD (IX+d),n
        CALL XYPLANT,STXYN
        LOOSE
STXYN:  ATCODE3
        LDA M+
        ATPLANT TL
        STA M+
        NEXT 4
; ---- INC (IX+d) and DEC (IX+d)
        PLACE $DD,$34           ; INC (IX+d)
        CALL XYPLANT,INCXYM
        LOOSE
INCXYM: ATPLANT TL
        INC M+
        STA ZR+
        STI #K_INC
        NEXT 3
        PLACE $DD,$35           ; DEC (IX+d)
        CALL XYPLANT,DECXYM
        LOOSE
DECXYM: ATPLANT TL
        DEC M+
        STA ZR+
        STI #K_DEC
        NEXT 3
; ---- The eight sums with (IX+d)
        PLACE $DD,$86           ; ADD A,(IX+d)
        CALL XYGET,ADD3
        LOOSE
ADD3:   DOADD
        NEXT 3
        PLACE $DD,$8E           ; ADC A,(IX+d)
        CALL XYGET,ADC3
        LOOSE
ADC3:   DOADC
        NEXT 3
        PLACE $DD,$96           ; SUB (IX+d)
        CALL XYGET,SUB3
        LOOSE
SUB3:   DOSUB
        NEXT 3
        PLACE $DD,$9E           ; SBC A,(IX+d)
        CALL XYGET,SBC3
        LOOSE
SBC3:   DOSBC
        NEXT 3
        PLACE $DD,$A6           ; AND (IX+d)
        CALL XYGET,AND3
        LOOSE
AND3:   DOAND
        NEXT 3
        PLACE $DD,$AE           ; XOR (IX+d)
        CALL XYGET,XOR3
        LOOSE
XOR3:   DOXOR
        NEXT 3
        PLACE $DD,$B6           ; OR (IX+d)
        CALL XYGET,OR3
        LOOSE
OR3:    DOOR
        NEXT 3
        PLACE $DD,$BE           ; CP (IX+d)
        CALL XYGET,CP3
        LOOSE
CP3:    DOCP
        NEXT 3
; ---- The halves of IX and IY as registers. Zilog's manual does not have these, but the chip does and programs use them.
;      H stands for the high half, and L for the low one
        PLACE $DD,$44           ; LD B,IXH
        ATXYH
        LDA M+
        STA BB
        JMP NX2
        PLACE $DD,$45           ; LD B,IXL
        ATXYL
        LDA M+
        STA BB
        JMP NX2
        PLACE $DD,$4C           ; LD C,IXH
        ATXYH
        LDA M+
        STA CC
        JMP NX2
        PLACE $DD,$4D           ; LD C,IXL
        ATXYL
        LDA M+
        STA CC
        JMP NX2
        PLACE $DD,$54           ; LD D,IXH
        ATXYH
        LDA M+
        STA DD
        JMP NX2
        PLACE $DD,$55           ; LD D,IXL
        ATXYL
        LDA M+
        STA DD
        JMP NX2
        PLACE $DD,$5C           ; LD E,IXH
        ATXYH
        LDA M+
        STA EE
        JMP NX2
        PLACE $DD,$5D           ; LD E,IXL
        ATXYL
        LDA M+
        STA EE
        JMP NX2
        PLACE $DD,$7C           ; LD A,IXH
        ATXYH
        LDA M+
        STA AA
        JMP NX2
        PLACE $DD,$7D           ; LD A,IXL
        ATXYL
        LDA M+
        STA AA
        JMP NX2
        PLACE $DD,$60           ; LD IXH,B
        LDA BB
        ATXYH
        STA M+
        JMP NX2
        PLACE $DD,$68           ; LD IXL,B
        LDA BB
        ATXYL
        STA M+
        JMP NX2
        PLACE $DD,$61           ; LD IXH,C
        LDA CC
        ATXYH
        STA M+
        JMP NX2
        PLACE $DD,$69           ; LD IXL,C
        LDA CC
        ATXYL
        STA M+
        JMP NX2
        PLACE $DD,$62           ; LD IXH,D
        LDA DD
        ATXYH
        STA M+
        JMP NX2
        PLACE $DD,$6A           ; LD IXL,D
        LDA DD
        ATXYL
        STA M+
        JMP NX2
        PLACE $DD,$63           ; LD IXH,E
        LDA EE
        ATXYH
        STA M+
        JMP NX2
        PLACE $DD,$6B           ; LD IXL,E
        LDA EE
        ATXYL
        STA M+
        JMP NX2
        PLACE $DD,$67           ; LD IXH,A
        LDA AA
        ATXYH
        STA M+
        JMP NX2
        PLACE $DD,$6F           ; LD IXL,A
        LDA AA
        ATXYL
        STA M+
        JMP NX2
        PLACE $DD,$64           ; LD IXH,IXH: nothing to do
        JMP NX2
        PLACE $DD,$6D           ; LD IXL,IXL: nothing to do
        JMP NX2
        PLACE $DD,$65           ; LD IXH,IXL
        ATXYL
        LDA M+
        STA M+
        JMP NX2
        PLACE $DD,$6C           ; LD IXL,IXH
        ATXYH
        LDA M+
        ATXYL
        STA M+
        JMP NX2
        PLACE $DD,$26           ; LD IXH,n
        ATCODE2
        LDA M+
        ATXYH
        STA M+
        NEXT 3
        PLACE $DD,$2E           ; LD IXL,n
        ATCODE2
        LDA M+
        ATXYL
        STA M+
        NEXT 3
        PLACE $DD,$24           ; INC IXH
        ATXYH
        INC M+
        JMP INCXY1
        PLACE $DD,$25           ; DEC IXH
        ATXYH
        DEC M+
        JMP DECXY1
        PLACE $DD,$2C           ; INC IXL
        ATXYL
        INC M+
        JMP INCXY1
        PLACE $DD,$2D           ; DEC IXL
        ATXYL
        DEC M+
        JMP DECXY1
        LOOSE
INCXY1: STA ZR+
        STI #K_INC
        NEXT 2
        LOOSE
DECXY1: STA ZR+
        STI #K_DEC
        NEXT 2
        PLACE $DD,$84           ; ADD A,IXH
        ATXYH
        LDA M+
        JMP ADD2
        PLACE $DD,$85           ; ADD A,IXL
        ATXYL
        LDA M+
        JMP ADD2
        PLACE $DD,$8C           ; ADC A,IXH
        ATXYH
        LDA M+
        JMP ADC2
        PLACE $DD,$8D           ; ADC A,IXL
        ATXYL
        LDA M+
        JMP ADC2
        PLACE $DD,$94           ; SUB IXH
        ATXYH
        LDA M+
        JMP SUB2
        PLACE $DD,$95           ; SUB IXL
        ATXYL
        LDA M+
        JMP SUB2
        PLACE $DD,$9C           ; SBC A,IXH
        ATXYH
        LDA M+
        JMP SBC2
        PLACE $DD,$9D           ; SBC A,IXL
        ATXYL
        LDA M+
        JMP SBC2
        PLACE $DD,$A4           ; AND IXH
        ATXYH
        LDA M+
        JMP AND2
        PLACE $DD,$A5           ; AND IXL
        ATXYL
        LDA M+
        JMP AND2
        PLACE $DD,$AC           ; XOR IXH
        ATXYH
        LDA M+
        JMP XOR2
        PLACE $DD,$AD           ; XOR IXL
        ATXYL
        LDA M+
        JMP XOR2
        PLACE $DD,$B4           ; OR IXH
        ATXYH
        LDA M+
        JMP OR2
        PLACE $DD,$B5           ; OR IXL
        ATXYL
        LDA M+
        JMP OR2
        PLACE $DD,$BC           ; CP IXH
        ATXYH
        LDA M+
        JMP CP2
        PLACE $DD,$BD           ; CP IXL
        ATXYL
        LDA M+
        JMP CP2
; ---- IX as a pair
        PLACE $DD,$21           ; LD IX,nn
        NXA PCL
        NXA PCL
        STA (XP)
        NXA PCL
        ATXYH
        STA M+
        NEXT1
        PLACE $DD,$2A           ; LD IX,(nn)
        NXA PCL
        NXA PCL
        LMPA
        STA (XP)
        LDA PCL+
        LMPA
        LMP
        INM
        LDA M+
        ATXYH
        STA M+
        NEXT 2                  ; (PC is on the third byte of four)
        PLACE $DD,$22           ; LD (nn),IX
        CALL PLANTNN2,STXYNN
        LOOSE
STXYNN: ATXYL
        LDA M+
        ATPLANT TL
        STA M+
        ATXYH
        LDA M+
        ATPLANT TL
        INM
        STA M+
        NEXT1
        PLACE $DD,$23           ; INC IX
        ATXYL
        INC M+
        JNZ NX2
        INC M+                  ; (MAR is on the high half)
        JMP NX2
        PLACE $DD,$2B           ; DEC IX
        LDA #$FF
        ATXYL
        ADDS M+
        JC  NX2
        DEC M+
        JMP NX2
; ADD IX,rr is as ADD HL,rr
        MACRO ADDXY
        LDA \2
        ATXYL
        ADDS M+
        LDA \1
        ATXYH
        XOR M+
        STA N1
        LDA \1
        ATXYH
        ADCS M+
        JMP ADDXY1
        ENDM
        PLACE $DD,$09           ; ADD IX,BC
        ADDXY BB,CC
        PLACE $DD,$19           ; ADD IX,DE
        ADDXY DD,EE
        PLACE $DD,$39           ; ADD IX,SP
        ADDXY SPH,SPL
        PLACE $DD,$29           ; ADD IX,IX
        ATXYL
        LDA M+
        STA EL
        ATXYH
        LDA M+
        STA EH
        ADDXY EH,EL
        LOOSE
ADDXY1: STA N3
        SBB A
        STA CF
        LDA #K_HN
        ORS MK
        NEXT 2
        PLACE $DD,$E5           ; PUSH IX
        SPDOWN PUSHXY1
PUSHXY1:PLANT SPH,SPL
        ATXYL
        LDA M+
        ATPLANT SPL
        STA M+
        ATXYH
        LDA M+
        ATPLANT SPL
        INM
        STA M+
        NEXT 2
        PLACE $DD,$E1           ; POP IX
        LDA SPL+
        PULLLO EL
        PULLHI EH,POPXY2
POPXY2: LDA EL
        STA (XP)
        LDA EH
        ATXYH
        STA M+
        NEXT 2
        PLACE $DD,$E3           ; EX (SP),IX
        LDA SPL+
        LMPA
        STA EL                  ; what its low half will be
        ATPAIR SPL
        INM
        LDA M+
        STA EH
        ATXYL
        LDA M+
        STA TL
        ATXYH
        LDA M+
        STA VV
        PUT VV,TL
        JMP POPXY2
        PLACE $DD,$E9           ; JP (IX)
        JUMPED 3
        ATXYH
        LDA M+
        STA PCH
        ATXYL
        LDA M+
        LANDED
        STA PCL+
        LMPD
        PLACE $DD,$F9           ; LD SP,IX
        ATXYL
        LDA M+
        STA SPL
        ATXYH
        LDA M+
        STA SPH
        NEXT 2
; ---- $DD $CB: the shifts and the single bits again, for the byte at IX + d. d comes third, and what to do fourth: so
;      there is no place for each, and it is worked out here. WL is the code, VV the byte, and EL which shift or which bit
;      If the code's last three bits are not 6, the answer goes to that register too: that is the chip's, and not the manual's
        PLACE $DD,$CB           ; $DD $CB d, and the code
        CALL XYPLANT,XYBIT
        LOOSE
XYBIT:  ATCODE3
        LDA M+
        STA WL
        SHR A
        SHR A
        SHR A
        AND #7
        STA EL
        ATPLANT TL
        LDA M+
        STA VV
        LDA WL
        AND #$C0
        JZ  XYSHIFT
        LDA EL
        ADD #MASKS
        LML A                   ; (MAR is in page $FE: it was just on WL)
        LDA M+
        STA EH                  ; the bit
        LDA WL
        JNN XYBIT1
        ADD A
        JN  XYSET
        LDA EH                  ; RES
        XOR #$FF
        AND VV
        JMP XYSTORE
        LOOSE
XYSET:  LDA EH
        OR  VV
        JMP XYSTORE
        LOOSE
XYBIT1: LDA EH
        AND VV
        STA ZR+
        STI #K_AND
        NEXT 4
        LOOSE
XYSHIFT:STC R_ROT,#>XYSHIFTED,#<XYSHIFTED
        LDA EL
        JZ  RLCV
        SUB #2
        JC  RRCV
        JZ  RLV
        SUB #2
        JC  RRV
        JZ  SLAV
        SUB #2
        JC  SRAV
        JZ  SLLV
        JMP SRLV
        LOOSE
XYSHIFTED:STA VV
        SBB A
        STA CF
        LDA VV
        STA ZR+
        STI #K_LOG
        JMP XYSTORE
        LOOSE
XYSTORE:STA VV
        ATPLANT TL
        STA M+
        LDA WL
        AND #7
        XOR #6
        JZ  NX4
        XOR #7                  ; the registers' cells are in the order C B E D L H: so it is the number with its last bit turned over,
        XOR #CF
        JZ  XYSTORE1            ;   but A, which is 7, would be the cell 6
        XOR #CF
        STA EL
        LDA VV
        STA (EL)
        NEXT 4
        LOOSE
XYSTORE1:LDA VV
        STA AA
        NEXT 4
