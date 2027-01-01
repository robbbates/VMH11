; ============================================================
;  A 6809, for VMH11: the 6809's ROM.
;
;  This ROM is a Motorola 6809. It reads a 6809 program out of RAM, an instruction at a time, and does what
;  each one says: every instruction of Motorola's manual, every addressing mode, and every flag, H too.
;  docs/6809.md says how to use it, and follows one instruction with a postbyte from its fetch to the next.
;  It is held to a second 6809, in C, by tools/m6809_bench.c: tools/m6809_ref.h is that one, and says
;  what this ROM does where the manual leaves the answer open.
;
;  The things that hold it up:
;     1. The 6809's memory is the machine's RAM, address for address. The ROM keeps $FA00 to $FEFF for
;        itself: a table, the card's buffer, the page SCR, and page $FE, which is the cells and not RAM at all.
;        A 6809 program must keep out of there. All the rest is the 6809's, $FF00 to $FFFF with its vectors too
;     2. An instruction's code is its handler's address, by DISP: PLACE $86 is the code $86, LDA #.
;        PC stays on the code until the instruction is done. Its last lines move PC on and go to the next
;        one: NEXT 2 for an instruction of two bytes. That takes 10 steps, and nothing shorter does it
;     3. A byte is stored through the page SCR: the macros PLANT and ATPLANT
;     4. After $10 or $11 the second code is the handler's address too. The prefix's handler puts it into
;        JH and JL and RET J goes there, as the Z80's ROM does after $CB. It moves PC on by one first, so a
;        handler after a prefix finds its operand where one on the first page does: one byte after PC.
;        The table T10, in RAM, has each second code's page, and 0 for a code that is no instruction
;     5. THE POSTBYTE of an indexed instruction is an address in the same way, and each of the 256 has a place
;        of 16 bytes: pages $30 to $3F. An instruction with a postbyte is done in three places:
;          - its code's place says where to go on, in R_IDX, and goes to the postbyte's place: the macro IDX
;          - the postbyte's place works out the address, with its register and its offset written into it.
;            It hands the address over in two halves, THE LOW BYTE IN EL AND THE HIGH BYTE IN A, and goes
;            on by RET IDX. A postbyte with bytes after it moves PC past those
;          - the instruction does its work there (AT_EA points MAR at the address), and ends with NEXT 2,
;            past the code and the postbyte
;        Direct and extended instructions that store hand their address over in the same way, and a direct
;        one then uses the indexed one's code: E_DIR and E_EXT
;
;  THE FLAGS are kept one to a cell, each in the form that is quickest to make and to test:
;     NF   bit 7 is N            ZF   0 is Z: the answer itself, or for 16 bits its two halves ORed
;     CF   C: 0 or $FF           HF   bit 4 is H            EFI  E, F and I, in their places in CC: $80, $40, $10
;     VF   V. $00 is off and $80 is on. Any other number says that V HAS NOT BEEN WORKED OUT: the last
;          instruction that set it was a subtract, a compare or a sum of 16 bits, and left a note of its
;          numbers instead of working V out, which would take it 8 steps more:
;            K_SUB8   8 bits: VB is the number that was taken away, and VR the answer. The number before
;                     is the two added, and that goes into VA. Then as for 16 bits
;            K_16     16 bits: V is bit 7 of (VA XOR VB) AND (VA XOR VR). The three are high halves: after a
;                     subtract the number before, the number taken away, and the answer
;          Hardly anything ever asks for V: BVC, BVS, the four branches on signed numbers, and whatever
;          makes all of CC. Those call VSURE first, which works V out of the note and stores it as $00
;          or $80. Every instruction that changes V stores VF, so an old note is never taken for a new one,
;          and nothing but the instructions that leave a note writes VA, VB or VR.
;  CCGET makes the 6809's CC of the flags, and CCPUT takes one apart.
;  H, and V after an add of 8 bits, are worked out at once: XOR three bytes after a sum, the number before,
;  the number added and the answer. Bit 7 of that is the carry into bit 7, and bit 4 the carry into bit 4,
;  which is H. The carry out is CF, and V is the two carries XORed. So TX keeps the first two XORed.
;
;  WHERE THE PIECES GO. A place of DISP's is 32 bytes, a postbyte's 16, and one after a prefix 8 or more. The
;  assembler puts each LOOSE piece where it fits, and cuts a piece that fits nowhere, with a JMP between the
;  parts, which costs 3 steps. Two things keep the busy paths short:
;     LOOSE WHOLE    a piece that programs run through often. Those are placed first, and never cut
;     LOOSE $38      a piece that is jumped to from that page, on a path that is taken often: a jump inside
;                    a page is a step shorter, whether it is taken or not. The same for the TWINS of BBACK
;  tools/test_6809.py profile says which instructions take the steps. If a change makes the ROM grow, look at
;  6809.lst for JMP ON..., the jumps that the assembler put in, on the paths that matter.
;
;  Nothing interrupts: there are no interrupts on VMH11. SWI, SWI2 and SWI3 work. SYNC goes straight on.
;  CWAI does its AND, sets E and stacks everything, and goes on as if an interrupt had come whose handler
;  was only RTI. A code that is no instruction stops the machine and says where it was.
;
;  The code $01 is not a 6809 instruction: here it is a call to the ROM, with a byte after it that says
;  which. It is how the 6809's own drivers for FLEX get a character, send one, or read the card.
; ============================================================

; ---- where things are in RAM
T10     = $FA00         ; a byte for each code after $10: its handler's page, or 0 if it is no instruction
SDBUF   = $FB00         ; one sector of the card: 2 pages
SCR     = $FD00         ; the page that stores go through
                        ; $FE00: the cells below, and the UART

; ---- page $FE: the 16 registers, which take a step less to read or to store than a cell does. They are what
;      the most instructions use: X and Y are cells, for S and U are used more. (Counted: with X in S's place the
;      five jobs of docs/6809.md take 0.3% longer, and with Y there 0.7%.) The low half of a pair comes first,
;      so that LDA low+ and LMP point MAR at the address in the pair. The first eight have XOR and the short
;      STC, for the flags; the last eight have LML, which AT_EA needs for EL
VF      = $00           ; V: $00, $80, or a note. See THE FLAGS
CF      = $01           ; C: 0 or $FF
NF      = $02           ; N, in bit 7
ZF      = $03           ; Z: 0 if it is on
BB      = $04           ; B. B and A are D
JH      = $05           ; where RET J goes: page, then low byte. After a prefix, or for a postbyte, the
JL      = $06           ;   code is the low byte
R_J     = JH
SL      = $07           ; S
SH      = $08
EL      = $09           ; the address that an instruction works on: its low byte is handed over here,
EH      = $0A           ;   and its high byte in A. EH is for the instruction to keep that in
PCL     = $0B           ; PC: where the instruction being done begins, or after a prefix its second code
PCH     = $0C
UL      = $0D           ; U. It is the register that the programs use most to point with: TSC's BASICs keep
UH      = $0E           ;   their stack of numbers in it, and B8Script its data stack
AA      = $0F           ; A. It is the last register, so that the two cells after it follow it:
DL      = BB            ;   (so that a macro can name D's halves as it names X's: DL and DH)
DH      = AA
; ---- page $FE: cells
VB      = $10           ; the note for V, when VF says there is one: see THE FLAGS. LDA AA+ leaves MAR on VB,
VR      = $11           ;   so a subtract from A reads VB and stores VR with M+, a step less each than by name
VA      = $12
XL      = $13           ; X
XH      = $14
YL      = $15           ; Y
YH      = $16
DPR     = $17           ; DP
HF      = $18           ; H, in bit 4
EFI     = $19           ; E, F and I, in their own places: $80, $40, $10. The rest of it is 0
TB      = $1A           ; bytes to hand, between two instructions nobody needs them:
TX      = $1B           ;   TX is what a sum's two numbers XORed were
TH      = $1C           ;   TH and TL: 16 bits, high half first
TL      = $1D
TS      = $1E
T1      = $1F
T2      = $20
OH      = VB            ; the number that a sum of 16 bits takes away is fetched into OH and OL, and the number
OL      = TL            ;   that ADDD adds into PH and PL: so the fetch stores a half of the note for V
PH      = VR
PL      = TL
PB      = $21           ; the postbyte of TFR and EXG
R_IDX   = $22           ; where an indexed instruction goes on, when its address is worked out
R_BODY  = $24           ;   and where it goes on after [ ], when R_IDX has been lent to INDL
WL      = $26           ; a second pair to hand, for EXG
WH      = $27
MSK     = $28           ; which registers PSHS, PULS, PSHU and PULU take
CNT     = $29           ; a count
OUTB    = $2A           ; a character on its way out, for SAYC
R_TGO   = $2B           ; TGO's way back: its own, for the routines TGO goes to by RET J call others, and
                        ;   the assembler cannot see that they are inside it
        RETURNS $30,$4F         ; the ways back from the routines. The assembler shares them out
; ---- the card
BL      = $50           ; where the next byte of a sector goes. Low byte, then page
BH      = $51
PG      = $52           ; pages of the sector still to do
SDS     = $53           ; the byte on its way to the card or back
SDSEL   = $54           ; what MCR is with the clock low: $2F holds the card, $27 lets it go
SDP     = $55           ; which byte of a command is next
SDPN    = $56           ; where SDP starts: so many bytes are fetched before a command
SDIDLE  = $57           ; what the card says while there is nothing to say
SDTO    = $58           ; how long to wait for it: two bytes
SDTO2   = $59
SDN     = $5A           ; tries at starting a card
C0      = $5B           ; a command to the card: six bytes. C2 to C4 are the sector's number
C1      = $5C
C2      = $5D
C3      = $5E
C4      = $5F
C5      = $60
R_FAIL  = $61           ; where to go if the card fails: whoever asks for the card says first. Page, then low byte,
                        ;   so $61 and $62
SDUP    = $63           ; 1 when the card has been started, and has not failed since
; ---- FLEX's disks
CURV    = $64           ; 1 if SDBUF holds the card's sector LS2 LS3 LS4
LS2     = $65
LS3     = $66
LS4     = $67
DRV     = $68           ; the drive that FLEX has chosen: 0 to 3
ODRV    = $69           ;   and while another one is looked at
SPT     = $6A           ; four cells: how many sectors a track has, on each drive's disk. 0: not known yet
TRK     = $6E           ; FLEX's track and sector,
SEC     = $6F           ;   side by side
IXL     = $70           ; the sector's number in the disk's image: TRK x SPT + SEC - 1
IXH     = $71
HP      = $72           ; the page in SDBUF that has that sector: one card sector is two of FLEX's
GTRY    = $73           ; GETSEC: how many more times the card may be tried,
GFAIL   = $74           ;   and its caller's R_FAIL, while GETSEC has its own there (two cells)
LP      = $76           ; LOADFLEX: where the next byte is, in the page HP
LCNT    = $77           ;   how many bytes of a record are still to come
XFRL    = $78           ;   and where FLEX is to start
XFRH    = $79
STP     = EL            ; the page at the start: start-disk.asm says what these are. The 6809 has not begun yet
SDFLD   = $7A
STQR    = $7B
STQP    = $7C
STN     = $7D
SDT     = $7E
STW     = $7F
STQ     = $80           ; (and 40 after it)
SDNAME  = $CD00         ; (FLEX itself is loaded there right after that)

; ---- page $FE: the UART. Always store to it by naming its cell: docs/instruction-set.md says why
RBR     = $F8           ; a character in, or out
DLM     = $F9
FCR     = $FA
LCR     = $FB           ; the line control register. It is 0 after a reset and at no other time
MCR     = $FC           ; flow control, and three pins to the card: data 1, clock 4, select 8
LSR     = $FD           ; bit 0: a character has come. Bit 5: one may be sent
MSR     = $FE           ; bit 7: the card's data line. Every one of these four pins is upside down

; ---- what VF holds when V has not been worked out: see THE FLAGS
K_SUB8  = 1
K_16    = 2

; ---- the places of the postbytes, of the codes after a prefix, and of two tables of the ROM's own
        PREFIX $100,$30,15      ; the postbytes: page (postbyte AND 15) XOR $30, so $30 to $3F, 16 bytes apart.
                                ;   (PC has six bits for a page, so the ROM only has to OR the postbyte with $30)
        PREFIX $10,$2F          ; after $10: page (code AND 7) XOR $2F, so $28 to $2F, 8 bytes apart
        PREFIX $200,$27         ; pages $20 to $27: the codes after $11, TFR's and EXG's registers, and the calls
                                ;   to the ROM. See the code $11, TGO, and the code $01

; ============================================================
;  Macros
; ============================================================

; ---- The next instruction, after one of one byte. 6 steps: PC = PC + 1, and the code there is the place its handler is at. Go there. If PC
;      went into its next page, NXD has no steps left for the jump. Then it goes on with the two lines behind it, and they do it
        MACRO NEXT1
        NXD PCL
        LDA PCL+
        LMPD
        ENDM

; ---- The same after an instruction of \1 bytes, 2 to 4. 9 steps. LMPD with a condition is what listens: it does not jump while somebody
;      knocks at the machine's /IRQ. NXD and DISP do not listen. Nothing knocks yet
        MACRO NEXT
        LDA #\1
        ADDS PCL
        LMPD JNC
        JMP NEXTC
        ENDM

; ---- The instruction that PC is at now: after one that has moved PC itself. 6 steps
        MACRO NEXT0
        LDA PCL+
        LMPD
        ENDM

; ---- PC = PC + \1. \2 is the next line
        MACRO PCADD
        LDA #\1
        ADDS PCL
        JNC \2
        INC PCH
        ENDM

; ---- MAR = the address in a pair of registers. \1 is the pair's low one. A is left as that
        MACRO ATPAIR
        LDA \1+
        LMP
        ENDM

; ---- The same for a pair of cells that are not registers
        MACRO ATPAIRC
        LDA \1
        INM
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

; ---- THE ADDRESS THAT AN INSTRUCTION WORKS ON is handed to it in two halves: its low byte in EL, and its high
;      byte in A. A postbyte's place leaves it so, and so do E_DIR and E_EXT below.
;      AT_EA points MAR there, for an instruction that reads. A is left alone.
;      PLANT_EA gets ready to store there: ATPLANT EL then points MAR there, as often as is wanted, and
;      leaves A alone, which by then has the byte to store
        MACRO AT_EA
        LML EL                  ; MAR's low half = EL. (Its high half is $FE for a moment)
        LMH A
        ENDM
        MACRO PLANT_EA
        LML EL,#>SCR
        STA M+
        ENDM

; ---- The addressing modes without a postbyte. Each starts with MAR on the byte after the code, where DISP
;      leaves it. M_ leaves MAR on the byte that the instruction works on: for those that only read a byte.
;      E_ hands the address over, in EL and A: for those that store, or read two bytes
        MACRO M_DIR             ; direct: DP and the byte after the code
        LDA M+
        LDM DPR
        LMP
        ENDM
        MACRO M_EXT             ; extended: the two bytes after the code, high first
        LDA M+
        LML M+
        LMH A
        ENDM
        MACRO E_DIR
        LDA M+
        STA EL
        LDA DPR
        ENDM
        MACRO E_EXT             ; (the low byte first, which is the second of the two)
        INM
        LDA M+
        STA EL
        ATCODE1
        LDA M+
        ENDM

; ---- Indexed: go to the postbyte's place, which works out the address and goes on at \1.
;      IDX is for an instruction of the first page, with MAR on the postbyte, and IDX2 for one after a prefix.
        MACRO IDX
        LDA M+
        STA JL                  ; the postbyte is the low byte of its place,
        OR  #$30
        STA JH                  ;   and its last four bits say which of the pages $30 to $3F
        STC R_IDX,#>\1,#<\1
        RET J
        ENDM
        MACRO IDX2
        ATCODE1
        IDX \1
        ENDM

; ---- What a postbyte's place is made of. \1 is the register: X, Y, U or S. Each leaves the address's low
;      byte in EL and its high byte in A; RET IDX, or for [ ] JMP IND, comes after it
        MACRO M_R               ; ,R
        LDA \1L
        STA EL
        LDA \1H
        ENDM
        MACRO M_UP              ; n,R with n from 1 to 15: \2 is n
        LDA \1L
        ADD #\2
        STA EL
        LDA \1H
        ADC #0
        ENDM
        MACRO M_DN              ; n,R with n from -16 to -1: \2 is n as a byte, $F0 to $FF. Adding that carries
        LDA \1L                 ;   unless the low half goes below 0: so the high half gets $FF and the carry
        ADD #\2
        STA EL
        LDA \1H
        ADC #$FF
        ENDM
        MACRO M_ADD             ; A + R, for an A from 0 to 127
        ADD \1L
        STA EL
        LDA \1H
        ADC #0
        ENDM
        MACRO M_SUB             ; A + R, for an A from $80 to $FF, which is -128 to -1
        ADD \1L
        STA EL
        LDA \1H
        ADC #$FF
        ENDM
        MACRO M_ACC             ; A,R and B,R: \2 is AA or BB
        LDA \2
        JN  MNEG_\1
        M_ADD \1
        ENDM
        MACRO M_AI              ; [A,R]
        LDA AA
        JN  MAIN_\1
        M_ADD \1
        ENDM
        MACRO M_RI1             ; ,R+: the address is R as it was, and then R counts up
        LDA \1L
        STA EL
        INC \1L
        JZ  MUP_\1
        LDA \1H
        ENDM
        MACRO M_RI2             ; ,R++
        LDA \1L
        STA EL
        LDA #2
        ADDS \1L
        JC  MUP_\1
        LDA \1H
        ENDM
        MACRO M_RD              ; ,-R and ,--R: R counts down first, by adding \2, $FF or $FE, and the address is R
        LDA #\2
        ADDS \1L
        STA EL
        JNC MDN_\1
        LDA \1H
        ENDM

; ---- The flags. NZ: N and Z are A's. NZV0: and V is off: what AND, OR, EOR, LD and ST leave.
;      KEEPC: C = the machine's carry. A is lost: it is CF afterwards
        MACRO NZ
        STA NF
        STA ZF
        ENDM
        MACRO NZV0
        STA NF
        STA ZF
        STC VF,#0
        ENDM
        MACRO KEEPC
        SBB A                   ; A - A - the carry: $FF if there was a carry, and 0 if not. The carry stays
        STA CF
        ENDM

; ---- N, Z, C and V worked out at once, for the few sums that leave no note. A is the answer, the machine's carry
;      is the 6809's, and TX is the two numbers XORed. FL8 is for SBC, which leaves H as it was, and FL8H for an add
        MACRO FL8
        NZ
        KEEPC
        XOR NF
        XOR TX                  ; the answer XOR TX XOR the carry: bit 7 is V
        AND #$80
        STA VF
        ENDM
        MACRO FL8H
        NZ
        XOR TX
        STA HF                  ; the carry into bit 4 is in bit 4
        KEEPC
        XOR HF
        AND #$80
        STA VF
        ENDM

; ---- The 8-bit sums, of the accumulator \1 and the byte at MAR.
;      A subtract and a compare leave the note for V: the number taken away in VB, and the answer in VR.
;      A_SUBA and A_CMPA are the same for A alone, a step shorter twice over: VB and VR are the two cells after AA
        MACRO A_SUB
        LDA M+
        STA VB
        LDA \1
        SUB VB
        STA VR
        STA \1
        NZ
        KEEPC
        STC VF,#K_SUB8
        ENDM
        MACRO A_CMP
        LDA M+
        STA VB
        LDA \1
        SUB VB
        STA VR
        NZ
        KEEPC
        STC VF,#K_SUB8
        ENDM
        MACRO A_SUBA
        LDA M+
        STA VB
        LDA AA+                 ; (MAR is on VB now,
        SUB M+                  ;   and then on VR)
        STA M+
        STA AA
        NZ
        KEEPC
        STC VF,#K_SUB8
        ENDM
        MACRO A_CMPA
        LDA M+
        STA VB
        LDA AA+
        SUB M+
        STA M+
        NZ
        KEEPC
        STC VF,#K_SUB8
        ENDM
        MACRO A_SBC
        LDA M+
        STA TB
        XOR \1
        STA TX
        LDA CF
        ADD A                   ; the 6809's carry into the machine's
        LDA \1
        SBB TB
        STA \1
        FL8
        ENDM
        MACRO A_ADD
        LDA M+
        STA TB
        XOR \1
        STA TX
        LDA \1
        ADD TB
        STA \1
        FL8H
        ENDM
        MACRO A_ADC
        LDA M+
        STA TB
        XOR \1
        STA TX
        LDA CF
        ADD A
        LDA \1
        ADC TB
        STA \1
        FL8H
        ENDM
        MACRO A_AND             ; (the byte first: to read the accumulator moves MAR)
        LDA M+
        AND \1
        STA \1
        NZV0
        ENDM
        MACRO A_BIT
        LDA M+
        AND \1
        NZV0
        ENDM
        MACRO A_OR
        LDA M+
        OR  \1
        STA \1
        NZV0
        ENDM
        MACRO A_EOR
        LDA M+
        XOR \1
        STA \1
        NZV0
        ENDM
        MACRO A_LD
        LDA M+
        STA \1
        NZV0
        ENDM

; ---- Store \1 at the address handed over. N and Z are \1's, and V is off
        MACRO ST8
        PLANT_EA
        LDA \1
        ATPLANT EL
        STA M+
        NZV0
        ENDM
        MACRO ST16              ; \1H and \1L, high half first
        PLANT_EA
        LDA \1H
        ATPLANT EL
        STA M+
        STA NF
        LDA \1L
        ATPLANT EL
        INM
        STA M+
        OR  NF                  ; (which is the high half)
        STA ZF
        STC VF,#0
        ENDM

; ---- Two bytes from the address handed over into the pair \1H and \1L. The second byte comes first: INM takes MAR
;      to it, across a page too, and then the pair EL EH points at the first. LD16: and N and Z are theirs, V is off
        MACRO R16
        STA EH
        AT_EA
        INM
        LDA M+
        STA \1L
        LDA EL+
        LMPA
        STA \1H
        ENDM
        MACRO LD16
        R16 \1
        STA NF
        OR  \1L
        STA ZF
        STC VF,#0
        ENDM
; ---- The same from the two bytes after the code. (MAR is on the first)
        MACRO I16
        LDA M+
        STA \1H
        ATCODE2
        LDA M+
        STA \1L
        ENDM
        MACRO LD16I
        LDA M+
        STA \1H
        STA NF
        ATCODE2
        LDA M+
        STA \1L
        OR  \1H
        STA ZF
        STC VF,#0
        ENDM

; ---- The 16-bit sums. The pair \1H \1L less the number in OH and OL, or D plus the number in PH and PL.
;      Each leaves the note for V in VA, VB and VR, as K_16 has it: a subtract the high halves of the number
;      before, the number taken away (OH is VB) and the answer; an add those of the answer and of its two
;      numbers (PH is VR), for which the same XORs give the overflow
        MACRO Q_SUB16
        LDA \1L
        SUB OL
        STA \1L
        STA ZF                  ; (the low half, for Z)
        LDA \1H
        STA VA
        SBB OH
        STA \1H
        STA NF
        STA VR
        OR  ZF
        STA ZF
        KEEPC
        STC VF,#K_16
        ENDM
        MACRO Q_CMP16
        LDA \1L
        SUB OL
        STA ZF                  ; (the low half, for Z)
        LDA \1H
        STA VA
        SBB OH
        STA NF
        STA VR
        OR  ZF
        STA ZF
        KEEPC
        STC VF,#K_16
        ENDM
        MACRO Q_ADD16           ; (D only: LDA AA+ leaves MAR on VB, and then it is on VR, which is PH)
        LDA BB
        ADD PL
        STA BB
        STA ZF                  ; (the low half, for Z)
        LDA AA+
        STA M+                  ; VB: the number before
        ADC M+                  ; VR: the number added
        STA AA
        STA NF
        STA VA                  ; and the answer
        OR  ZF
        STA ZF
        KEEPC
        STC VF,#K_16
        ENDM

; ---- The instructions on one byte: of A, of B, or of a byte in memory. Each is two macros: _DO makes the answer
;      in A of the number in A, and _FL sets the flags when the answer has been stored. Between the two nothing
;      changes A or the machine's carry
        MACRO NEG_DO
        STA VB                  ; 0 - the number: a subtract like any other, and noted as one
        LDA #0
        SUB VB
        ENDM
        MACRO NEG_FL
        STA VR
        NZ
        KEEPC
        STC VF,#K_SUB8
        ENDM
        MACRO COM_DO
        XOR #$FF
        ENDM
        MACRO COM_FL
        NZV0
        STC CF,#$FF
        ENDM
        MACRO LSR_DO
        ADD #0                  ; (the carry off: a 0 goes in at the top)
        SHR A
        ENDM
        MACRO LSR_FL
        NZ
        KEEPC
        ENDM
        MACRO ROR_DO            ; (C is in the machine's carry already: UNAC and RMWC put it there)
        SHR A
        ENDM
        MACRO ROR_FL
        NZ
        KEEPC
        ENDM
        MACRO ASR_DO
        STA T1
        ADD A                   ; bit 7 into the carry, and so back in at the top
        LDA T1
        SHR A
        ENDM
        MACRO ASR_FL
        NZ
        KEEPC
        ENDM
        MACRO ASL_DO
        ADD A
        ENDM
        MACRO ASL_FL
        NZ
        KEEPC
        XOR NF                  ; V = N XOR C
        AND #$80
        STA VF
        ENDM
        MACRO ROL_DO            ; (C is in the machine's carry already)
        ADC A
        ENDM
        MACRO ROL_FL
        ASL_FL
        ENDM
        MACRO DEC_FL            ; DEC and INC leave C alone. V is on only if the answer is $7F: it was $80
        NZ
        XOR #$7F
        V_IF0
        ENDM
        MACRO INC_FL            ;   and for INC if it is $80: it was $7F
        NZ
        XOR #$80
        V_IF0
        ENDM
        MACRO V_IF0             ; V on if A is 0, and off if not: 0 - 1 borrows, and SHR brings the borrow in at the top
        SUB #1
        LDA #0
        SHR A
        STA VF
        ENDM
        MACRO CLR_FL
        STC NF,#0,#0            ; N off, Z on
        STC VF,#0,#0            ; V off, C off
        ENDM

; ---- \2 on the accumulator \1. UNAC is for ROR and ROL, which take C in
        MACRO UNA
        LDA \1
        \2_DO
        STA \1
        \2_FL
        ENDM
        MACRO UNAC
        LDA CF
        ADD A                   ; the 6809's C into the machine's carry
        LDA \1
        \2_DO
        STA \1
        \2_FL
        ENDM
; ---- The same on the byte at the address handed over: \1 is which
        MACRO RMW
        PLANT_EA
        AT_EA
        LDA M+
        \1_DO
        ATPLANT EL
        STA M+
        \1_FL
        ENDM
        MACRO RMWC
        PLANT_EA
        LDA CF
        ADD A
        ATPLANT EL
        LDA M+
        \1_DO
        ATPLANT EL
        STA M+
        \1_FL
        ENDM

; ---- S = S - 2, and PC pushed there, high half first. \1 is the line after SDOWN2
        MACRO SDOWN2
        LDA #$FE
        ADDS SL
        JC  \1
        DEC SH
        ENDM
        MACRO PUSHPC
        PLANT SH,SL
        LDA PCH
        ATPLANT SL
        STA M+
        LDA PCL
        ATPLANT SL
        INM
        STA M+
        ENDM

; ---- A 6809 vector: PC = the two bytes at $FF\1, high first
        MACRO VECTOR
        LML #$\1
        LMH #$FF
        LDA M+
        STA TB
        LML #$\1+1
        LMH #$FF
        LDA M+
        STA PCL
        LDA TB
        STA PCH
        ENDM

; ============================================================
;  The way from one instruction to the next
; ============================================================

        LOOSE
NEXTC:  INC PCH                 ; PC's low half came round to 0: the next page
        LML PCL
        LMH A
        DISP
        LOOSE
GO:     NEXT0                   ; the instruction at PC: from a reset, or a jump

; ============================================================
;  The first page's instructions that the tables at the end do not have
; ============================================================

        PLACE $12               ; NOP
        NEXT1
        PLACE $13               ; SYNC: nothing interrupts, so there is nothing to wait for
        NEXT1

; ---- the branches. A branch's offset is the byte after its code, from the instruction after it.
;      Each has what it does when it is taken in its own place, so that the test before it jumps only when it is not
        MACRO BR_TAKE           ; the branch is taken: PC = PC + 2 + the offset
        ATCODE1
        LDA M+
        JN  BBACK
        ADD #2
        ADDS PCL
        LMPD JNC                ; (MAR was on PCH)
        JC  NEXTC               ; (which it is, here. JC and not JMP, for the place's piece goes on after this)
        ENDM
        PLACE $20               ; BRA: MAR is on the offset still
        LDA M+
        JN  BBACK
        ADD #2
        ADDS PCL
        LMPD JNC
        JMP NEXTC

; ---- A branch back: an offset from $80 up is one below 0, A - 256. It is written out for each page where a branch
;      that is taken often has its place, so that the jump here is a short one: see TWINS in tools/asm.py
        TWINS BBACK,BBACK_0,BBACK_2,BBACK_4,BBACK_5,BBACK_6,BBACK_7
        LOOSE
BBACK:  ADD #2
        JC  BBF                 ; (it was $FE or $FF: 0 or 1 on, after the 2, and so not back after all)
        ADDS PCL
        LMP
        DISP JC                 ; A - 256: if the low half came round, the high half stays
        JNC PREVC               ; (which it is, here. JNC and not JMP, for the piece goes on)
BBF:    ADDS PCL
        LMPD JNC
        JMP NEXTC
        LOOSE $00
BBACK_0:ADD #2
        JC  BBF_0               ; (it was $FE or $FF: 0 or 1 on, after the 2, and so not back after all)
        ADDS PCL
        LMP
        DISP JC                 ; A - 256: if the low half came round, the high half stays
        JNC PREVC               ; (which it is, here. JNC and not JMP, for the piece goes on)
BBF_0:  ADDS PCL
        LMPD JNC
        JMP NEXTC
        LOOSE $02
BBACK_2:ADD #2
        JC  BBF_2               ; (it was $FE or $FF: 0 or 1 on, after the 2, and so not back after all)
        ADDS PCL
        LMP
        DISP JC                 ; A - 256: if the low half came round, the high half stays
        JNC PREVC               ; (which it is, here. JNC and not JMP, for the piece goes on)
BBF_2:  ADDS PCL
        LMPD JNC
        JMP NEXTC
        LOOSE $04
BBACK_4:ADD #2
        JC  BBF_4               ; (it was $FE or $FF: 0 or 1 on, after the 2, and so not back after all)
        ADDS PCL
        LMP
        DISP JC                 ; A - 256: if the low half came round, the high half stays
        JNC PREVC               ; (which it is, here. JNC and not JMP, for the piece goes on)
BBF_4:  ADDS PCL
        LMPD JNC
        JMP NEXTC
        LOOSE $05
BBACK_5:ADD #2
        JC  BBF_5               ; (it was $FE or $FF: 0 or 1 on, after the 2, and so not back after all)
        ADDS PCL
        LMP
        DISP JC                 ; A - 256: if the low half came round, the high half stays
        JNC PREVC               ; (which it is, here. JNC and not JMP, for the piece goes on)
BBF_5:  ADDS PCL
        LMPD JNC
        JMP NEXTC
        LOOSE $06
BBACK_6:ADD #2
        JC  BBF_6               ; (it was $FE or $FF: 0 or 1 on, after the 2, and so not back after all)
        ADDS PCL
        LMP
        DISP JC                 ; A - 256: if the low half came round, the high half stays
        JNC PREVC               ; (which it is, here. JNC and not JMP, for the piece goes on)
BBF_6:  ADDS PCL
        LMPD JNC
        JMP NEXTC
        LOOSE $07
BBACK_7:ADD #2
        JC  BBF_7               ; (it was $FE or $FF: 0 or 1 on, after the 2, and so not back after all)
        ADDS PCL
        LMP
        DISP JC                 ; A - 256: if the low half came round, the high half stays
        JNC PREVC               ; (which it is, here. JNC and not JMP, for the piece goes on)
BBF_7:  ADDS PCL
        LMPD JNC
        JMP NEXTC
        LOOSE                   ; BSR's way back: PC is past the instruction already, so no 2 on the offset
BBACK3: ADDS PCL
        LMP
        DISP JC
        JMP PREVC
        LOOSE
PREVC:  DEC PCH                 ; PC's low half went below 0: the page before
        LML PCL
        LMH A
        DISP
        PLACE $21               ; BRN
        NEXT 2
        PLACE $22               ; BHI
        LDA CF                  ; if C and Z are both off
        JNZ BHIN
        LDA ZF
        JZ  BHIN
        BR_TAKE
BHIN:   NEXT 2
        PLACE $23               ; BLS
        LDA CF                  ; if C or Z is on
        JNZ BLST
        LDA ZF
        JNZ BLSN
BLST:
        BR_TAKE
BLSN:   NEXT 2
        PLACE $24               ; BCC
        LDA CF
        JNZ BCCN
        BR_TAKE
BCCN:   NEXT 2
        PLACE $25               ; BCS
        LDA CF
        JZ  BCSN
        BR_TAKE
BCSN:   NEXT 2
        PLACE $26               ; BNE
        LDA ZF
        JZ  BNEN
        BR_TAKE
BNEN:   NEXT 2
        PLACE $27               ; BEQ
        LDA ZF
        JNZ BEQN
        BR_TAKE
BEQN:   NEXT 2
        PLACE $28               ; BVC
        CALL VSURE
        LDA VF
        JNZ BVCN
        BR_TAKE
BVCN:   NEXT 2
        PLACE $29               ; BVS
        CALL VSURE
        LDA VF
        JZ  BVSN
        BR_TAKE
BVSN:   NEXT 2
        PLACE $2A               ; BPL
        LDA NF
        JN  BPLN
        BR_TAKE
BPLN:   NEXT 2
        PLACE $2B               ; BMI
        LDA NF
        JNN BMIN
        BR_TAKE
BMIN:   NEXT 2
        PLACE $2C               ; BGE
        CALL VSURE              ; if N and V are the same
        LDA NF
        XOR VF
        JN  BGEN
        BR_TAKE
BGEN:   NEXT 2
        PLACE $2D               ; BLT
        CALL VSURE
        LDA NF
        XOR VF
        JNN BLTN
        BR_TAKE
BLTN:   NEXT 2
        PLACE $2E               ; BGT
        LDA ZF                  ; if Z is off, and N and V are the same
        JZ  BGTN
        CALL VSURE
        LDA NF
        XOR VF
        JN  BGTN
        BR_TAKE
BGTN:   NEXT 2
        PLACE $2F               ; BLE
        LDA ZF                  ; if Z is on, or N and V are not the same
        JZ  BLET
        CALL VSURE
        LDA NF
        XOR VF
        JNN BLEN
BLET:
        BR_TAKE
BLEN:   NEXT 2

; ---- the long branches: their offset is two bytes, from the instruction after them. PC is on the
;      code: on $16 or $17, or on the code after $10, so that each is 3 bytes from there on
        PLACE $16               ; LBRA
        LDA M+
        STA TH                  ; the offset's high half
LBRA1:  ATCODE2
        LDA M+                  ;   and its low half, and the 3
        ADD #3
        JNC LBRA2
        STA TL
        INC TH
        LDA TL
LBRA2:  ADDS PCL
        LDA TH
        ADCS PCH
        NEXT0
        LOOSE
LTAKE:  ATCODE1                 ; after $10, a long branch that is taken
        LDA M+
        STA TH
        JMP LBRA1

        PLACE $17               ; LBSR
        LDA M+
        STA TH
        PCADD 2,LBSR1           ; PC on the offset's low half,
LBSR1:  LDA PCL+
        LMPA
        STA TL
        PCADD 1,LBSR2           ;   and past it: where to come back to
LBSR2:  SDOWN2 LBSR3
LBSR3:  PUSHPC
        LDA TL
        ADDS PCL
        LDA TH
        ADCS PCH
        NEXT0

        PLACE $8D               ; BSR
        LDA M+
        STA TB                  ; the offset
        PCADD 2,BSR1            ; PC past the instruction: where to come back to
BSR1:   SDOWN2 BSR2
BSR2:   PUSHPC
        LDA TB
        JN  BBACK3              ; (PC is past the instruction already: so no 2 on it)
        ADDS PCL
        LMPD JNC
        JMP NEXTC

; ---- JSR: PC is moved past the instruction first, and pushed. Then it is the address handed over
        PLACE $9D               ; JSR <
        E_DIR
        JMP JSR_X
        PLACE $AD               ; JSR ,
        IDX JSR_X
        PLACE $BD               ; JSR >
        E_EXT
        STA EH
        LDA #3
        JMP JSRN
        LOOSE WHOLE
JSR_X:  STA EH                  ; (the address's high byte, kept while PC is pushed)
        LDA #2
JSRN:   ADDS PCL
        JNC JSRGO
        INC PCH
JSRGO:  SDOWN2 JSRGO1
JSRGO1: PUSHPC
        LDA EH
        STA PCH
        LDA EL
        STA PCL+                ; (MAR is on PCH now)
        LMPD

        PLACE $39               ; RTS
RTSGO:  LDA SL+
        LMPA                    ; PC's high half, from where S points,
        STA PCH
        ATPAIR SL
        INM
        LDA M+                  ;   and its low half, one further on
        STA PCL
        LDA #2
        ADDS SL
        JNC RTS1
        INC SH
RTS1:   NEXT0

; ---- the long branches after $10. PC is on the code after $10
        PLACE $10,$21           ; LBRN
K10_21:
        NEXT 3
        PLACE $10,$22           ; LBHI
K10_22:
        JMP LBHI0
        LOOSE
LBHI0:
        LDA CF                  ; if C and Z are both off
        JNZ LBHIN
        LDA ZF
        JZ  LBHIN
        JMP LTAKE
        LOOSE
LBHIN:  NEXT 3
        PLACE $10,$23           ; LBLS
K10_23:
        JMP LBLS0
        LOOSE
LBLS0:
        LDA CF                  ; if C or Z is on
        JNZ LBLST
        LDA ZF
        JNZ LBLSN
LBLST:
        JMP LTAKE
        LOOSE
LBLSN:  NEXT 3
        PLACE $10,$24           ; LBCC
K10_24:
        JMP LBCC0
        LOOSE
LBCC0:
        LDA CF
        JNZ LBCCN
        JMP LTAKE
        LOOSE
LBCCN:  NEXT 3
        PLACE $10,$25           ; LBCS
K10_25:
        JMP LBCS0
        LOOSE
LBCS0:
        LDA CF
        JZ  LBCSN
        JMP LTAKE
        LOOSE
LBCSN:  NEXT 3
        PLACE $10,$26           ; LBNE
K10_26:
        JMP LBNE0
        LOOSE
LBNE0:
        LDA ZF
        JZ  LBNEN
        JMP LTAKE
        LOOSE
LBNEN:  NEXT 3
        PLACE $10,$27           ; LBEQ
K10_27:
        JMP LBEQ0
        LOOSE
LBEQ0:
        LDA ZF
        JNZ LBEQN
        JMP LTAKE
        LOOSE
LBEQN:  NEXT 3
        PLACE $10,$28           ; LBVC
K10_28:
        JMP LBVC0
        LOOSE
LBVC0:
        CALL VSURE
        LDA VF
        JNZ LBVCN
        JMP LTAKE
        LOOSE
LBVCN:  NEXT 3
        PLACE $10,$29           ; LBVS
K10_29:
        JMP LBVS0
        LOOSE
LBVS0:
        CALL VSURE
        LDA VF
        JZ  LBVSN
        JMP LTAKE
        LOOSE
LBVSN:  NEXT 3
        PLACE $10,$2A           ; LBPL
K10_2A:
        JMP LBPL0
        LOOSE
LBPL0:
        LDA NF
        JN  LBPLN
        JMP LTAKE
        LOOSE
LBPLN:  NEXT 3
        PLACE $10,$2B           ; LBMI
K10_2B:
        JMP LBMI0
        LOOSE
LBMI0:
        LDA NF
        JNN LBMIN
        JMP LTAKE
        LOOSE
LBMIN:  NEXT 3
        PLACE $10,$2C           ; LBGE
K10_2C:
        JMP LBGE0
        LOOSE
LBGE0:
        CALL VSURE              ; if N and V are the same
        LDA NF
        XOR VF
        JN  LBGEN
        JMP LTAKE
        LOOSE
LBGEN:  NEXT 3
        PLACE $10,$2D           ; LBLT
K10_2D:
        JMP LBLT0
        LOOSE
LBLT0:
        CALL VSURE
        LDA NF
        XOR VF
        JNN LBLTN
        JMP LTAKE
        LOOSE
LBLTN:  NEXT 3
        PLACE $10,$2E           ; LBGT
K10_2E:
        JMP LBGT0
        LOOSE
LBGT0:
        LDA ZF                  ; if Z is off, and N and V are the same
        JZ  LBGTN
        CALL VSURE
        LDA NF
        XOR VF
        JN  LBGTN
        JMP LTAKE
        LOOSE
LBGTN:  NEXT 3
        PLACE $10,$2F           ; LBLE
K10_2F:
        JMP LBLE0
        LOOSE
LBLE0:
        LDA ZF                  ; if Z is on, or N and V are not the same
        JZ  LBLET
        CALL VSURE
        LDA NF
        XOR VF
        JNN LBLEN
LBLET:
        JMP LTAKE
        LOOSE
LBLEN:  NEXT 3

; ---- the two prefixes. PC moves on to the second code, and the second code says where to go
        PLACE $10               ; the table T10, in RAM, says which page the second code's place is in,
        LDA M+                  ;   and that says too whether it is an instruction at all: so the codes that
        STA JL                  ;   are none need no places, which would cut two pages of the ROM into bits
        LML A,#>T10
        LDA M+
        JZ  BAD_10              ; (PC is still on the $10)
        STA JH
        INC PCL
        JNZ P10A
        INC PCH
P10A:   RET J
        PLACE $11               ; only 9 codes after $11 are instructions: SWI3 ($3F), and CMPU and CMPS
        LDA M+                  ;   ($83, $8C, $93, $9C, $A3, $AC, $B3, $BC: from $80 to $BF, ending in 3 or C).
        STA JL                  ;   Any other is found here, so there are no places for them. The 9 have theirs
        XOR #$3F                ;   in the small table
        JZ  P11OK
        LDA JL
        AND #$C0
        XOR #$80
        JNZ BAD                 ; (PC is still on the $11)
        LDA JL
        AND #$0F
        XOR #$03
        JZ  P11OK
        XOR #$0F                ; ($03 XOR $0C: so 0 if it ended in C)
        JNZ BAD
P11OK:  LDA JL
        AND #7
        XOR #$27
        STA JH
        INC PCL
        JNZ P11A
        INC PCH
P11A:   RET J

        LOOSE $10
BAD_10: JMP BAD                 ; (in the page of the code $10's place, for a short jump there)

; ---- T10 written, after a reset: 0 for every code, and then its place's page for each code that is an instruction
        LOOSE
T10SET: STC CNT,#0
T10S1:  LML CNT,#>T10
        STI #0
        INC CNT
        JNZ T10S1
        AT  T10+$21
        BYTES >K10_21,>K10_22,>K10_23,>K10_24,>K10_25,>K10_26,>K10_27,>K10_28
        BYTES >K10_29,>K10_2A,>K10_2B,>K10_2C,>K10_2D,>K10_2E,>K10_2F
        AT  T10+$3F
        BYTES >K10_3F
        AT  T10+$83
        BYTES >K10_83
        AT  T10+$8C
        BYTES >K10_8C
        AT  T10+$8E
        BYTES >K10_8E
        AT  T10+$93
        BYTES >K10_93
        AT  T10+$9C
        BYTES >K10_9C
        AT  T10+$9E
        BYTES >K10_9E,>K10_9F
        AT  T10+$A3
        BYTES >K10_A3
        AT  T10+$AC
        BYTES >K10_AC
        AT  T10+$AE
        BYTES >K10_AE,>K10_AF
        AT  T10+$B3
        BYTES >K10_B3
        AT  T10+$BC
        BYTES >K10_BC
        AT  T10+$BE
        BYTES >K10_BE,>K10_BF
        AT  T10+$CE
        BYTES >K10_CE
        AT  T10+$DE
        BYTES >K10_DE,>K10_DF
        AT  T10+$EE
        BYTES >K10_EE,>K10_EF
        AT  T10+$FE
        BYTES >K10_FE,>K10_FF
        RET T10SET

; ============================================================
;  The postbytes. Each place hands the address over, EL its low byte and A its high, and goes on by RET IDX.
;  One with bytes after it moves PC past them first, so that the instruction's NEXT 2 ends past them
; ============================================================

; ---- The postbytes: 256 places, 16 bytes apart. Each works out its address by itself, with its register and
;      its offset written into it, and ends by going on to the instruction: RET IDX.
        PLACE $100,$00 ; 0,X
        M_R  X
        RET IDX
        PLACE $100,$01 ; 1,X
        M_UP X,1
        RET IDX
        PLACE $100,$02 ; 2,X
        M_UP X,2
        RET IDX
        PLACE $100,$03 ; 3,X
        M_UP X,3
        RET IDX
        PLACE $100,$04 ; 4,X
        M_UP X,4
        RET IDX
        PLACE $100,$05 ; 5,X
        M_UP X,5
        RET IDX
        PLACE $100,$06 ; 6,X
        M_UP X,6
        RET IDX
        PLACE $100,$07 ; 7,X
        M_UP X,7
        RET IDX
        PLACE $100,$08 ; 8,X
        M_UP X,8
        RET IDX
        PLACE $100,$09 ; 9,X
        M_UP X,9
        RET IDX
        PLACE $100,$0A ; 10,X
        M_UP X,10
        RET IDX
        PLACE $100,$0B ; 11,X
        M_UP X,11
        RET IDX
        PLACE $100,$0C ; 12,X
        M_UP X,12
        RET IDX
        PLACE $100,$0D ; 13,X
        M_UP X,13
        RET IDX
        PLACE $100,$0E ; 14,X
        M_UP X,14
        RET IDX
        PLACE $100,$0F ; 15,X
        M_UP X,15
        RET IDX
        PLACE $100,$10 ; -16,X
        M_DN X,$F0
        RET IDX
        PLACE $100,$11 ; -15,X
        M_DN X,$F1
        RET IDX
        PLACE $100,$12 ; -14,X
        M_DN X,$F2
        RET IDX
        PLACE $100,$13 ; -13,X
        M_DN X,$F3
        RET IDX
        PLACE $100,$14 ; -12,X
        M_DN X,$F4
        RET IDX
        PLACE $100,$15 ; -11,X
        M_DN X,$F5
        RET IDX
        PLACE $100,$16 ; -10,X
        M_DN X,$F6
        RET IDX
        PLACE $100,$17 ; -9,X
        M_DN X,$F7
        RET IDX
        PLACE $100,$18 ; -8,X
        M_DN X,$F8
        RET IDX
        PLACE $100,$19 ; -7,X
        M_DN X,$F9
        RET IDX
        PLACE $100,$1A ; -6,X
        M_DN X,$FA
        RET IDX
        PLACE $100,$1B ; -5,X
        M_DN X,$FB
        RET IDX
        PLACE $100,$1C ; -4,X
        M_DN X,$FC
        RET IDX
        PLACE $100,$1D ; -3,X
        M_DN X,$FD
        RET IDX
        PLACE $100,$1E ; -2,X
        M_DN X,$FE
        RET IDX
        PLACE $100,$1F ; -1,X
        M_DN X,$FF
        RET IDX
        PLACE $100,$20 ; 0,Y
        M_R  Y
        RET IDX
        PLACE $100,$21 ; 1,Y
        M_UP Y,1
        RET IDX
        PLACE $100,$22 ; 2,Y
        M_UP Y,2
        RET IDX
        PLACE $100,$23 ; 3,Y
        M_UP Y,3
        RET IDX
        PLACE $100,$24 ; 4,Y
        M_UP Y,4
        RET IDX
        PLACE $100,$25 ; 5,Y
        M_UP Y,5
        RET IDX
        PLACE $100,$26 ; 6,Y
        M_UP Y,6
        RET IDX
        PLACE $100,$27 ; 7,Y
        M_UP Y,7
        RET IDX
        PLACE $100,$28 ; 8,Y
        M_UP Y,8
        RET IDX
        PLACE $100,$29 ; 9,Y
        M_UP Y,9
        RET IDX
        PLACE $100,$2A ; 10,Y
        M_UP Y,10
        RET IDX
        PLACE $100,$2B ; 11,Y
        M_UP Y,11
        RET IDX
        PLACE $100,$2C ; 12,Y
        M_UP Y,12
        RET IDX
        PLACE $100,$2D ; 13,Y
        M_UP Y,13
        RET IDX
        PLACE $100,$2E ; 14,Y
        M_UP Y,14
        RET IDX
        PLACE $100,$2F ; 15,Y
        M_UP Y,15
        RET IDX
        PLACE $100,$30 ; -16,Y
        M_DN Y,$F0
        RET IDX
        PLACE $100,$31 ; -15,Y
        M_DN Y,$F1
        RET IDX
        PLACE $100,$32 ; -14,Y
        M_DN Y,$F2
        RET IDX
        PLACE $100,$33 ; -13,Y
        M_DN Y,$F3
        RET IDX
        PLACE $100,$34 ; -12,Y
        M_DN Y,$F4
        RET IDX
        PLACE $100,$35 ; -11,Y
        M_DN Y,$F5
        RET IDX
        PLACE $100,$36 ; -10,Y
        M_DN Y,$F6
        RET IDX
        PLACE $100,$37 ; -9,Y
        M_DN Y,$F7
        RET IDX
        PLACE $100,$38 ; -8,Y
        M_DN Y,$F8
        RET IDX
        PLACE $100,$39 ; -7,Y
        M_DN Y,$F9
        RET IDX
        PLACE $100,$3A ; -6,Y
        M_DN Y,$FA
        RET IDX
        PLACE $100,$3B ; -5,Y
        M_DN Y,$FB
        RET IDX
        PLACE $100,$3C ; -4,Y
        M_DN Y,$FC
        RET IDX
        PLACE $100,$3D ; -3,Y
        M_DN Y,$FD
        RET IDX
        PLACE $100,$3E ; -2,Y
        M_DN Y,$FE
        RET IDX
        PLACE $100,$3F ; -1,Y
        M_DN Y,$FF
        RET IDX
        PLACE $100,$40 ; 0,U
        M_R  U
        RET IDX
        PLACE $100,$41 ; 1,U
        M_UP U,1
        RET IDX
        PLACE $100,$42 ; 2,U
        M_UP U,2
        RET IDX
        PLACE $100,$43 ; 3,U
        M_UP U,3
        RET IDX
        PLACE $100,$44 ; 4,U
        M_UP U,4
        RET IDX
        PLACE $100,$45 ; 5,U
        M_UP U,5
        RET IDX
        PLACE $100,$46 ; 6,U
        M_UP U,6
        RET IDX
        PLACE $100,$47 ; 7,U
        M_UP U,7
        RET IDX
        PLACE $100,$48 ; 8,U
        M_UP U,8
        RET IDX
        PLACE $100,$49 ; 9,U
        M_UP U,9
        RET IDX
        PLACE $100,$4A ; 10,U
        M_UP U,10
        RET IDX
        PLACE $100,$4B ; 11,U
        M_UP U,11
        RET IDX
        PLACE $100,$4C ; 12,U
        M_UP U,12
        RET IDX
        PLACE $100,$4D ; 13,U
        M_UP U,13
        RET IDX
        PLACE $100,$4E ; 14,U
        M_UP U,14
        RET IDX
        PLACE $100,$4F ; 15,U
        M_UP U,15
        RET IDX
        PLACE $100,$50 ; -16,U
        M_DN U,$F0
        RET IDX
        PLACE $100,$51 ; -15,U
        M_DN U,$F1
        RET IDX
        PLACE $100,$52 ; -14,U
        M_DN U,$F2
        RET IDX
        PLACE $100,$53 ; -13,U
        M_DN U,$F3
        RET IDX
        PLACE $100,$54 ; -12,U
        M_DN U,$F4
        RET IDX
        PLACE $100,$55 ; -11,U
        M_DN U,$F5
        RET IDX
        PLACE $100,$56 ; -10,U
        M_DN U,$F6
        RET IDX
        PLACE $100,$57 ; -9,U
        M_DN U,$F7
        RET IDX
        PLACE $100,$58 ; -8,U
        M_DN U,$F8
        RET IDX
        PLACE $100,$59 ; -7,U
        M_DN U,$F9
        RET IDX
        PLACE $100,$5A ; -6,U
        M_DN U,$FA
        RET IDX
        PLACE $100,$5B ; -5,U
        M_DN U,$FB
        RET IDX
        PLACE $100,$5C ; -4,U
        M_DN U,$FC
        RET IDX
        PLACE $100,$5D ; -3,U
        M_DN U,$FD
        RET IDX
        PLACE $100,$5E ; -2,U
        M_DN U,$FE
        RET IDX
        PLACE $100,$5F ; -1,U
        M_DN U,$FF
        RET IDX
        PLACE $100,$60 ; 0,S
        M_R  S
        RET IDX
        PLACE $100,$61 ; 1,S
        M_UP S,1
        RET IDX
        PLACE $100,$62 ; 2,S
        M_UP S,2
        RET IDX
        PLACE $100,$63 ; 3,S
        M_UP S,3
        RET IDX
        PLACE $100,$64 ; 4,S
        M_UP S,4
        RET IDX
        PLACE $100,$65 ; 5,S
        M_UP S,5
        RET IDX
        PLACE $100,$66 ; 6,S
        M_UP S,6
        RET IDX
        PLACE $100,$67 ; 7,S
        M_UP S,7
        RET IDX
        PLACE $100,$68 ; 8,S
        M_UP S,8
        RET IDX
        PLACE $100,$69 ; 9,S
        M_UP S,9
        RET IDX
        PLACE $100,$6A ; 10,S
        M_UP S,10
        RET IDX
        PLACE $100,$6B ; 11,S
        M_UP S,11
        RET IDX
        PLACE $100,$6C ; 12,S
        M_UP S,12
        RET IDX
        PLACE $100,$6D ; 13,S
        M_UP S,13
        RET IDX
        PLACE $100,$6E ; 14,S
        M_UP S,14
        RET IDX
        PLACE $100,$6F ; 15,S
        M_UP S,15
        RET IDX
        PLACE $100,$70 ; -16,S
        M_DN S,$F0
        RET IDX
        PLACE $100,$71 ; -15,S
        M_DN S,$F1
        RET IDX
        PLACE $100,$72 ; -14,S
        M_DN S,$F2
        RET IDX
        PLACE $100,$73 ; -13,S
        M_DN S,$F3
        RET IDX
        PLACE $100,$74 ; -12,S
        M_DN S,$F4
        RET IDX
        PLACE $100,$75 ; -11,S
        M_DN S,$F5
        RET IDX
        PLACE $100,$76 ; -10,S
        M_DN S,$F6
        RET IDX
        PLACE $100,$77 ; -9,S
        M_DN S,$F7
        RET IDX
        PLACE $100,$78 ; -8,S
        M_DN S,$F8
        RET IDX
        PLACE $100,$79 ; -7,S
        M_DN S,$F9
        RET IDX
        PLACE $100,$7A ; -6,S
        M_DN S,$FA
        RET IDX
        PLACE $100,$7B ; -5,S
        M_DN S,$FB
        RET IDX
        PLACE $100,$7C ; -4,S
        M_DN S,$FC
        RET IDX
        PLACE $100,$7D ; -3,S
        M_DN S,$FD
        RET IDX
        PLACE $100,$7E ; -2,S
        M_DN S,$FE
        RET IDX
        PLACE $100,$7F ; -1,S
        M_DN S,$FF
        RET IDX
        PLACE $100,$80 ; ,X+
        M_RI1 X
        RET IDX
        PLACE $100,$81 ; ,X++
MRI2_X: M_RI2 X
        RET IDX
        PLACE $100,$82 ; ,-X
        M_RD X,$FF
        RET IDX
        PLACE $100,$83 ; ,--X
MRD2_X: M_RD X,$FE
        RET IDX
        PLACE $100,$84 ; ,X
        M_R  X
        RET IDX
        PLACE $100,$85 ; B,X
MB_X:   M_ACC X,BB
        RET IDX
        PLACE $100,$86 ; A,X
        M_ACC X,AA
        RET IDX
        PLACE $100,$87 ; no mode
        JMP BADPB
        PLACE $100,$88 ; n8,X
M8_X:   INC PCL                 ; PC on the postbyte: the instruction's NEXT 2 then goes past the offset too
        JZ  M8W_X
M8B_X:  LMP
        INM
        LDA M+                  ; the offset
        JN  MNEG_X
        M_ADD X
        RET IDX
        PLACE $100,$89 ; n16,X
M16_X:  LDA #2
        ADDS PCL                ; PC on the offset's first byte
        JC  M16W_X
M16B_X: LMP
        INM                     ; its low half first, for the carry
        LDA M+
        ADD XL
        STA EL
        LDA PCL+
        LMPA                    ; and then its high half
        ADC XH
        RET IDX
        PLACE $100,$8A ; no mode
        JMP BADPB
        PLACE $100,$8B ; D,X
MD_X:   LDA BB
        ADD XL
        STA EL
        LDA AA
        ADC XH
        RET IDX
        PLACE $100,$8C ; n8,PC
        JMP M8P
        PLACE $100,$8D ; n16,PC
        JMP M16P
        PLACE $100,$8E ; no mode
        JMP BADPB
        PLACE $100,$8F ; no mode
        JMP BADPB
        PLACE $100,$90 ; no mode
        JMP BADPB
        PLACE $100,$91 ; [,X++]
        CALL INDSET,MRI2_X
        PLACE $100,$92 ; no mode
        JMP BADPB
        PLACE $100,$93 ; [,--X]
        CALL INDSET,MRD2_X
        PLACE $100,$94 ; [,X]
        M_R  X
        JMP IND
        PLACE $100,$95 ; [B,X]
        CALL INDSET,MB_X
        PLACE $100,$96 ; [A,X]
        M_AI X
        JMP IND
        PLACE $100,$97 ; no mode
        JMP BADPB
        PLACE $100,$98 ; [n8,X]
        CALL INDSET,M8_X
        PLACE $100,$99 ; [n16,X]
        CALL INDSET,M16_X
        PLACE $100,$9A ; no mode
        JMP BADPB
        PLACE $100,$9B ; [D,X]
        CALL INDSET,MD_X
        PLACE $100,$9C ; [n8,PC]
        CALL INDSET,M8P
        PLACE $100,$9D ; [n16,PC]
        CALL INDSET,M16P
        PLACE $100,$9E ; no mode
        JMP BADPB
        PLACE $100,$9F ; [n16]
        JMP MX16I
        PLACE $100,$A0 ; ,Y+
        M_RI1 Y
        RET IDX
        PLACE $100,$A1 ; ,Y++
MRI2_Y: M_RI2 Y
        RET IDX
        PLACE $100,$A2 ; ,-Y
        M_RD Y,$FF
        RET IDX
        PLACE $100,$A3 ; ,--Y
MRD2_Y: M_RD Y,$FE
        RET IDX
        PLACE $100,$A4 ; ,Y
        M_R  Y
        RET IDX
        PLACE $100,$A5 ; B,Y
MB_Y:   M_ACC Y,BB
        RET IDX
        PLACE $100,$A6 ; A,Y
        M_ACC Y,AA
        RET IDX
        PLACE $100,$A7 ; no mode
        JMP BADPB
        PLACE $100,$A8 ; n8,Y
M8_Y:   INC PCL                 ; PC on the postbyte: the instruction's NEXT 2 then goes past the offset too
        JZ  M8W_Y
M8B_Y:  LMP
        INM
        LDA M+                  ; the offset
        JN  MNEG_Y
        M_ADD Y
        RET IDX
        PLACE $100,$A9 ; n16,Y
M16_Y:  LDA #2
        ADDS PCL                ; PC on the offset's first byte
        JC  M16W_Y
M16B_Y: LMP
        INM                     ; its low half first, for the carry
        LDA M+
        ADD YL
        STA EL
        LDA PCL+
        LMPA                    ; and then its high half
        ADC YH
        RET IDX
        PLACE $100,$AA ; no mode
        JMP BADPB
        PLACE $100,$AB ; D,Y
MD_Y:   LDA BB
        ADD YL
        STA EL
        LDA AA
        ADC YH
        RET IDX
        PLACE $100,$AC ; n8,PC
        JMP M8P
        PLACE $100,$AD ; n16,PC
        JMP M16P
        PLACE $100,$AE ; no mode
        JMP BADPB
        PLACE $100,$AF ; no mode
        JMP BADPB
        PLACE $100,$B0 ; no mode
        JMP BADPB
        PLACE $100,$B1 ; [,Y++]
        CALL INDSET,MRI2_Y
        PLACE $100,$B2 ; no mode
        JMP BADPB
        PLACE $100,$B3 ; [,--Y]
        CALL INDSET,MRD2_Y
        PLACE $100,$B4 ; [,Y]
        M_R  Y
        JMP IND
        PLACE $100,$B5 ; [B,Y]
        CALL INDSET,MB_Y
        PLACE $100,$B6 ; [A,Y]
        M_AI Y
        JMP IND
        PLACE $100,$B7 ; no mode
        JMP BADPB
        PLACE $100,$B8 ; [n8,Y]
        CALL INDSET,M8_Y
        PLACE $100,$B9 ; [n16,Y]
        CALL INDSET,M16_Y
        PLACE $100,$BA ; no mode
        JMP BADPB
        PLACE $100,$BB ; [D,Y]
        CALL INDSET,MD_Y
        PLACE $100,$BC ; [n8,PC]
        CALL INDSET,M8P
        PLACE $100,$BD ; [n16,PC]
        CALL INDSET,M16P
        PLACE $100,$BE ; no mode
        JMP BADPB
        PLACE $100,$BF ; [n16]
        JMP MX16I
        PLACE $100,$C0 ; ,U+
        M_RI1 U
        RET IDX
        PLACE $100,$C1 ; ,U++
MRI2_U: M_RI2 U
        RET IDX
        PLACE $100,$C2 ; ,-U
        M_RD U,$FF
        RET IDX
        PLACE $100,$C3 ; ,--U
MRD2_U: M_RD U,$FE
        RET IDX
        PLACE $100,$C4 ; ,U
        M_R  U
        RET IDX
        PLACE $100,$C5 ; B,U
MB_U:   M_ACC U,BB
        RET IDX
        PLACE $100,$C6 ; A,U
        M_ACC U,AA
        RET IDX
        PLACE $100,$C7 ; no mode
        JMP BADPB
        PLACE $100,$C8 ; n8,U
M8_U:   INC PCL                 ; PC on the postbyte: the instruction's NEXT 2 then goes past the offset too
        JZ  M8W_U
M8B_U:  LMP
        INM
        LDA M+                  ; the offset
        JN  MNEG_U
        M_ADD U
        RET IDX
        PLACE $100,$C9 ; n16,U
M16_U:  LDA #2
        ADDS PCL                ; PC on the offset's first byte
        JC  M16W_U
M16B_U: LMP
        INM                     ; its low half first, for the carry
        LDA M+
        ADD UL
        STA EL
        LDA PCL+
        LMPA                    ; and then its high half
        ADC UH
        RET IDX
        PLACE $100,$CA ; no mode
        JMP BADPB
        PLACE $100,$CB ; D,U
MD_U:   LDA BB
        ADD UL
        STA EL
        LDA AA
        ADC UH
        RET IDX
        PLACE $100,$CC ; n8,PC
        JMP M8P
        PLACE $100,$CD ; n16,PC
        JMP M16P
        PLACE $100,$CE ; no mode
        JMP BADPB
        PLACE $100,$CF ; no mode
        JMP BADPB
        PLACE $100,$D0 ; no mode
        JMP BADPB
        PLACE $100,$D1 ; [,U++]
        CALL INDSET,MRI2_U
        PLACE $100,$D2 ; no mode
        JMP BADPB
        PLACE $100,$D3 ; [,--U]
        CALL INDSET,MRD2_U
        PLACE $100,$D4 ; [,U]
        M_R  U
        JMP IND
        PLACE $100,$D5 ; [B,U]
        CALL INDSET,MB_U
        PLACE $100,$D6 ; [A,U]
        M_AI U
        JMP IND
        PLACE $100,$D7 ; no mode
        JMP BADPB
        PLACE $100,$D8 ; [n8,U]
        CALL INDSET,M8_U
        PLACE $100,$D9 ; [n16,U]
        CALL INDSET,M16_U
        PLACE $100,$DA ; no mode
        JMP BADPB
        PLACE $100,$DB ; [D,U]
        CALL INDSET,MD_U
        PLACE $100,$DC ; [n8,PC]
        CALL INDSET,M8P
        PLACE $100,$DD ; [n16,PC]
        CALL INDSET,M16P
        PLACE $100,$DE ; no mode
        JMP BADPB
        PLACE $100,$DF ; [n16]
        JMP MX16I
        PLACE $100,$E0 ; ,S+
        M_RI1 S
        RET IDX
        PLACE $100,$E1 ; ,S++
MRI2_S: M_RI2 S
        RET IDX
        PLACE $100,$E2 ; ,-S
        M_RD S,$FF
        RET IDX
        PLACE $100,$E3 ; ,--S
MRD2_S: M_RD S,$FE
        RET IDX
        PLACE $100,$E4 ; ,S
        M_R  S
        RET IDX
        PLACE $100,$E5 ; B,S
MB_S:   M_ACC S,BB
        RET IDX
        PLACE $100,$E6 ; A,S
        M_ACC S,AA
        RET IDX
        PLACE $100,$E7 ; no mode
        JMP BADPB
        PLACE $100,$E8 ; n8,S
M8_S:   INC PCL                 ; PC on the postbyte: the instruction's NEXT 2 then goes past the offset too
        JZ  M8W_S
M8B_S:  LMP
        INM
        LDA M+                  ; the offset
        JN  MNEG_S
        M_ADD S
        RET IDX
        PLACE $100,$E9 ; n16,S
M16_S:  LDA #2
        ADDS PCL                ; PC on the offset's first byte
        JC  M16W_S
M16B_S: LMP
        INM                     ; its low half first, for the carry
        LDA M+
        ADD SL
        STA EL
        LDA PCL+
        LMPA                    ; and then its high half
        ADC SH
        RET IDX
        PLACE $100,$EA ; no mode
        JMP BADPB
        PLACE $100,$EB ; D,S
MD_S:   LDA BB
        ADD SL
        STA EL
        LDA AA
        ADC SH
        RET IDX
        PLACE $100,$EC ; n8,PC
        JMP M8P
        PLACE $100,$ED ; n16,PC
        JMP M16P
        PLACE $100,$EE ; no mode
        JMP BADPB
        PLACE $100,$EF ; no mode
        JMP BADPB
        PLACE $100,$F0 ; no mode
        JMP BADPB
        PLACE $100,$F1 ; [,S++]
        CALL INDSET,MRI2_S
        PLACE $100,$F2 ; no mode
        JMP BADPB
        PLACE $100,$F3 ; [,--S]
        CALL INDSET,MRD2_S
        PLACE $100,$F4 ; [,S]
        M_R  S
        JMP IND
        PLACE $100,$F5 ; [B,S]
        CALL INDSET,MB_S
        PLACE $100,$F6 ; [A,S]
        M_AI S
        JMP IND
        PLACE $100,$F7 ; no mode
        JMP BADPB
        PLACE $100,$F8 ; [n8,S]
        CALL INDSET,M8_S
        PLACE $100,$F9 ; [n16,S]
        CALL INDSET,M16_S
        PLACE $100,$FA ; no mode
        JMP BADPB
        PLACE $100,$FB ; [D,S]
        CALL INDSET,MD_S
        PLACE $100,$FC ; [n8,PC]
        CALL INDSET,M8P
        PLACE $100,$FD ; [n16,PC]
        CALL INDSET,M16P
        PLACE $100,$FE ; no mode
        JMP BADPB
        PLACE $100,$FF ; [n16]
        OR  A                   ; (this place is the ROM's last byte. OR A does nothing, and the ROM goes
                                ;   round to its first byte: NEG <, at the code $00, sends it on to MX16I)

; ---- What the places above jump to, for each register: the ends that are seldom wanted
        LOOSE
MNEG_X: M_SUB X                 ; A + X, for an A below 0: an offset, or A or B itself
        RET IDX
        LOOSE
MUP_X:  INC XH                  ; ,X+ and ,X++ when X's low half came round: the high half moves on,
        SUB #1                  ;   and the address has the old one
        RET IDX
        LOOSE
MDN_X:  LDA #$FF                ; ,-X and ,--X when X's low half went below 0: the high half goes down,
        ADDS XH                 ;   and the address has the new one
        RET IDX
        LOOSE
M8W_X:  INC PCH                 ; n8,X when PC's low half came round
        LDA PCL+
        JMP M8B_X
        LOOSE
M16W_X: INC PCH                 ; and n16,X
        LDA PCL+
        JMP M16B_X
        LOOSE
MAIN_X: M_SUB X                 ; [A,X] with A below 0
        JMP IND
        LOOSE
MNEG_Y: M_SUB Y                 ; A + Y, for an A below 0: an offset, or A or B itself
        RET IDX
        LOOSE $30
MUP_Y:  INC YH                  ; ,Y+ and ,Y++ when Y's low half came round: the high half moves on,
        SUB #1                  ;   and the address has the old one
        RET IDX
        LOOSE
MDN_Y:  LDA #$FF                ; ,-Y and ,--Y when Y's low half went below 0: the high half goes down,
        ADDS YH                 ;   and the address has the new one
        RET IDX
        LOOSE
M8W_Y:  INC PCH                 ; n8,Y when PC's low half came round
        LDA PCL+
        JMP M8B_Y
        LOOSE
M16W_Y: INC PCH                 ; and n16,Y
        LDA PCL+
        JMP M16B_Y
        LOOSE
MAIN_Y: M_SUB Y                 ; [A,Y] with A below 0
        JMP IND
        LOOSE $38
MNEG_U: M_SUB U                 ; A + U, for an A below 0: an offset, or A or B itself
        RET IDX
        LOOSE
MUP_U:  INC UH                  ; ,U+ and ,U++ when U's low half came round: the high half moves on,
        SUB #1                  ;   and the address has the old one
        RET IDX
        LOOSE
MDN_U:  LDA #$FF                ; ,-U and ,--U when U's low half went below 0: the high half goes down,
        ADDS UH                 ;   and the address has the new one
        RET IDX
        LOOSE $38
M8W_U:  INC PCH                 ; n8,U when PC's low half came round
        LDA PCL+
        JMP M8B_U
        LOOSE $39
M16W_U: INC PCH                 ; and n16,U
        LDA PCL+
        JMP M16B_U
        LOOSE
MAIN_U: M_SUB U                 ; [A,U] with A below 0
        JMP IND
        LOOSE $38
MNEG_S: M_SUB S                 ; A + S, for an A below 0: an offset, or A or B itself
        RET IDX
        LOOSE
MUP_S:  INC SH                  ; ,S+ and ,S++ when S's low half came round: the high half moves on,
        SUB #1                  ;   and the address has the old one
        RET IDX
        LOOSE
MDN_S:  LDA #$FF                ; ,-S and ,--S when S's low half went below 0: the high half goes down,
        ADDS SH                 ;   and the address has the new one
        RET IDX
        LOOSE $38
M8W_S:  INC PCH                 ; n8,S when PC's low half came round
        LDA PCL+
        JMP M8B_S
        LOOSE $39
M16W_S: INC PCH                 ; and n16,S
        LDA PCL+
        JMP M16B_S
        LOOSE
MAIN_S: M_SUB S                 ; [A,S] with A below 0
        JMP IND

; ---- PC's two. The offset counts from the instruction after this one
        LOOSE
M8P:    PCADD 1,M8P1            ; n,PC with n of 8 bits. PC on the postbyte: n counts from two bytes after that
M8P1:   ATCODE1
        LDA M+
        JN  M8PN
        ADD #2
M8PP:   ADD PCL
        STA EL
        LDA PCH
        ADC #0
        RET IDX
        LOOSE
M8PN:   ADD #2                  ; n below 0. (With the 2, $FE and $FF are 0 and 1, and not below 0 after all)
        JC  M8PP
        ADD PCL
        STA EL
        LDA PCH
        ADC #$FF
        RET IDX
        LOOSE
M16P:   PCADD 2,M16P1           ; n,PC with n of 16 bits. PC on n's first byte: n counts from two bytes after that
M16P1:  ATCODE1
        LDA M+                  ; its low half, and the 2
        ADD #2
        STA TL
        LDA PCL+
        LMPA
        ADC #0
        STA TH
        LDA TL
        ADD PCL
        STA EL
        LDA TH
        ADC PCH
        RET IDX
        LOOSE
MX16I:  PCADD 2,MX16I1          ; [n16]: PC on the address's first byte
MX16I1: ATCODE1
        LDA M+
        STA EL
        LDA PCL+
        LMPA
        JMP IND

; ---- [ ]: the address is the two bytes at the address that the mode works out. A place whose mode is short
;      ends with JMP IND in place of RET IDX. The others call INDSET with their mode as its way back,
;      CALL INDSET,M16_X: that lends R_IDX to INDL, which does the same and then goes on as the instruction asked
        MACRO IND2
        STA EH
        AT_EA
        LDA M+                  ; the high byte of the address that is there
        STA TB
        ATPAIR EL
        INM
        LDA M+                  ; and the low
        STA EL
        LDA TB
        ENDM
        LOOSE WHOLE
IND:    IND2
        RET IDX
        LOOSE
INDL:   IND2
        RET BODY
        LOOSE
INDSET: LDA R_IDX
        STA R_BODY
        LDA R_IDX+1
        STA R_BODY+1
        STC R_IDX,#>INDL,#<INDL
        RET INDSET

; ============================================================
;  LEA, and the other instructions on registers
; ============================================================

        PLACE $30               ; LEAX: Z, and nothing else
        IDX LEAX_X
        PLACE $31               ; LEAY
        IDX LEAY_X
        PLACE $32               ; LEAS: no flags
        IDX LEAS_X
        PLACE $33               ; LEAU
        IDX LEAU_X
        LOOSE WHOLE
LEAX_X: STA XH
        LDA EL
        STA XL
        OR  XH
        STA ZF
        NEXT 2
        LOOSE WHOLE
LEAY_X: STA YH
        LDA EL
        STA YL
        OR  YH
        STA ZF
        NEXT 2
        LOOSE
LEAS_X: STA SH
        LDA EL
        STA SL
        NEXT 2
        LOOSE
LEAU_X: STA UH
        LDA EL
        STA UL
        NEXT 2

        PLACE $3A               ; ABX: X + B, no flags
        LDA BB
        ADDS XL
        JNC ABX1
        INC XH
ABX1:   NEXT1

        PLACE $1D               ; SEX: A = B's sign. N and Z are D's
        LDA BB
        ADD A                   ; B's sign into the carry,
        SBB A                   ;   and $FF or 0 of that
        STA AA
        STA NF
        OR  BB
        STA ZF
        NEXT1

        PLACE $19               ; DAA: what to add, then the sum
        STC TB,#0
        LDA HF
        AND #$10
        JNZ DAA6
        LDA AA
        AND #$0F
        ADD #$F6                ; the low digit is more than 9 if this carries
        JNC DAA1
DAA6:   STC TB,#6
DAA1:   LDA CF
        JNZ DAA60
        LDA AA
        ADD #$66                ; and so is the high one, or it is 9 with the low one more
        JNC DAA2
DAA60:  LDA #$60
        ORS TB
DAA2:   LDA AA
        ADD TB
        STA AA
        STA NF
        STA ZF
        SBB A
        ORS CF                  ; C stays on if it was
        STC VF,#0
        NEXT1

        PLACE $3D               ; MUL: D = A times B. Z is D's, and C is bit 7 of B
        LDA AA
        STA T1
        LDA BB
        STA T2
        STC TH,#0,#0
        STC CNT,#8
        JMP MUL1
        LOOSE
MUL1:   LDA TL                  ; for each bit of B, from the top: the sum so far times 2,
        ADD A
        STA TL
        LDA TH
        ADC A
        STA TH
        LDA T2
        ADD A
        STA T2
        JNC MUL2
        LDA T1                  ;   and A on it, if the bit is on
        ADDS TL
        JNC MUL2
        INC TH
MUL2:   DEC CNT
        JNZ MUL1
        LDA TH
        STA AA
        OR  TL
        STA ZF
        LDA TL
        STA BB
        ADD A
        SBB A
        STA CF
        NEXT1

; ---- V, worked out if it has not been: see THE FLAGS. Afterwards VF is $00 or $80
        LOOSE
VSURE:  LDA VF
        AND #$7F
        JZ  VSURE9              ; it is $00 or $80 already
        XOR #K_SUB8
        JNZ VSURE2
        LDA VR                  ; a subtract of 8 bits: the number before is the answer and the number taken
        ADD VB                  ;   away, added. Then as for 16
        STA VA
VSURE2: LDA VA
        XOR VB
        STA TX
        LDA VA
        XOR VR
        AND TX                  ; the two numbers' signs differed, and the answer's is not the first one's
        AND #$80
        STA VF
VSURE9: RET VSURE

; ---- CC. CCGET makes it of the flags, in A; CCPUT takes A apart into them
        LOOSE
CCGET:  CALL VSURE
        LDA HF
        AND #$10
        ADD A
        OR  EFI
        STA T1
        LDA NF
        JNN CCG1
        LDA #8
        ORS T1
CCG1:   LDA ZF
        JNZ CCG2
        LDA #4
        ORS T1
CCG2:   LDA VF
        JNN CCG3
        LDA #2
        ORS T1
CCG3:   LDA CF
        AND #1
        OR  T1
        RET CCGET
        LOOSE
CCPUT:  STA T1
        AND #$D0
        STA EFI
        LDA T1
        AND #$20
        SHR A                   ; H into bit 4. (SHR brings the carry in at the top,
        AND #$10                ;   and this takes it out again)
        STA HF
        LDA T1
        AND #4
        XOR #4
        STA ZF
        LDA T1
        ADD A
        ADD A
        ADD A
        ADD A
        STA NF                  ; bit 3 is bit 7 now
        ADD A
        ADD A
        AND #$80                ; and bit 1: V, and nothing else in VF
        STA VF
        LDA T1
        SHR A                   ; bit 0 into the carry
        SBB A
        STA CF
        RET CCPUT

; ---- ORCC and ANDCC. Most masks turn one flag on or off, or only E, F and I: FLEX's ANDCC #$FE, for one, clears C
;      at the end of nearly every routine. Those go straight to their cell. Any other mask makes all of CC, as a
;      6809 does: CCGET, the OR or the AND, CCPUT
        PLACE $1A               ; ORCC #
        LDA M+
        STA T2
        XOR #$01
        JZ  ORC                 ; #$01: C on
        XOR #$05                ; (#$01 XOR #$04: it is #$04 now)
        JZ  ORZ                 ; #$04: Z on
        XOR #$06                ; (#$04 XOR #$02)
        JZ  ORV                 ; #$02: V on
        LDA T2
        AND #$2F                ; none of C, V, Z, N and H: only E, F and I change
        JZ  ORE
        CALL CCGET
        OR  T2
        CALL CCPUT
        NEXT 2
        LOOSE
ORC:    STC CF,#$FF
        NEXT 2
        LOOSE
ORZ:    STC ZF,#0
        NEXT 2
        LOOSE
ORV:    STC VF,#$80
        NEXT 2
        LOOSE
ORE:    LDA T2                  ; (the mask has no bits but E's, F's and I's, so EFI stays clean)
        ORS EFI
        NEXT 2

        PLACE $1C               ; ANDCC #
        LDA M+
        STA T2
        XOR #$FE
        JZ  ANDC                ; #$FE: C off
        XOR #$05                ; (#$FE XOR #$FB: it is #$FB now)
        JZ  ANDZ                ; #$FB: Z off
        XOR #$06                ; (#$FB XOR #$FD)
        JZ  ANDV                ; #$FD: V off
        LDA T2
        OR  #$D0                ; all of C, V, Z, N and H kept: only E, F and I change
        XOR #$FF
        JZ  ANDE
        CALL CCGET
        AND T2
        CALL CCPUT
        NEXT 2
        LOOSE
ANDC:   STC CF,#0
        NEXT 2
        LOOSE
ANDZ:   STC ZF,#1
        NEXT 2
        LOOSE
ANDV:   STC VF,#0
        NEXT 2
        LOOSE
ANDE:   LDA T2                  ; (EFI's other bits are 0, and stay 0)
        AND EFI
        STA M+                  ; (AND left MAR on EFI)
        NEXT 2

; ---- TFR and EXG. The postbyte's two halves name the registers. TGO goes to an entry of two tables in the small
;      table: the code r times 16 gets the register r into TH and TL, and r times 16 + 1 puts TH and TL
;      into it. A register of 8 bits takes the low half. Its high half, got, is $FF, or for CC and DP the same again
        LOOSE
TGO:    STA JL
        AND #7
        XOR #$27
        STA JH
        RET J

        PLACE $1F               ; TFR
        LDA M+
        STA PB
        PCADD 2,TFR1
TFR1:   LDA PB
        AND #$F0
        CALL TGO                ; get the first
        LDA PB
        ADD A
        ADD A
        ADD A
        ADD A
        OR  #1
        CALL TGO                ; and put it in the second
        NEXT0
        PLACE $1E               ; EXG
        LDA M+
        STA PB
        PCADD 2,EXG1
EXG1:   LDA PB
        AND #$F0
        CALL TGO                ; the first, kept in W
        LDA TH
        STA WH
        LDA TL
        STA WL
        LDA PB
        ADD A
        ADD A
        ADD A
        ADD A
        STA T2
        CALL TGO                ; the second,
        LDA PB
        AND #$F0
        OR  #1
        CALL TGO                ;   into the first
        LDA WH
        STA TH
        LDA WL
        STA TL
        LDA T2
        OR  #1
        CALL TGO                ; and the first into the second
        NEXT0

        PLACE $200,$00          ; get D
        LDA AA
        STA TH
        LDA BB
        STA TL
        RET TGO
        PLACE $200,$10          ; X
        LDA XH
        STA TH
        LDA XL
        STA TL
        RET TGO
        PLACE $200,$20          ; Y
        LDA YH
        STA TH
        LDA YL
        STA TL
        RET TGO
        PLACE $200,$30          ; U
        LDA UH
        STA TH
        LDA UL
        STA TL
        RET TGO
        PLACE $200,$40          ; S
        LDA SH
        STA TH
        LDA SL
        STA TL
        RET TGO
        PLACE $200,$50          ; PC: already past the instruction
        LDA PCH
        STA TH
        LDA PCL
        STA TL
        RET TGO
        PLACE $200,$80          ; A
        LDA AA
        STA TL
        STC TH,#$FF
        RET TGO
        PLACE $200,$90          ; B
        LDA BB
        STA TL
        STC TH,#$FF
        RET TGO
        PLACE $200,$A0          ; CC
        CALL CCGET
        STA TH
        STA TL
        RET TGO
        PLACE $200,$B0          ; DP
        LDA DPR
        STA TH
        STA TL
        RET TGO
        PLACE $200,$60          ; no register: $FFFF
        JMP TNONE
        PLACE $200,$70
        JMP TNONE
        PLACE $200,$C0
        JMP TNONE
        PLACE $200,$D0
        JMP TNONE
        PLACE $200,$E0
        JMP TNONE
        PLACE $200,$F0
        JMP TNONE
        LOOSE
TNONE:  STC TH,#$FF,#$FF
        RET TGO

        PLACE $200,$01          ; put D
        LDA TH
        STA AA
        LDA TL
        STA BB
        RET TGO
        PLACE $200,$11          ; X
        LDA TH
        STA XH
        LDA TL
        STA XL
        RET TGO
        PLACE $200,$21          ; Y
        LDA TH
        STA YH
        LDA TL
        STA YL
        RET TGO
        PLACE $200,$31          ; U
        LDA TH
        STA UH
        LDA TL
        STA UL
        RET TGO
        PLACE $200,$41          ; S
        LDA TH
        STA SH
        LDA TL
        STA SL
        RET TGO
        PLACE $200,$51          ; PC
        LDA TH
        STA PCH
        LDA TL
        STA PCL
        RET TGO
        PLACE $200,$81          ; A
        LDA TL
        STA AA
        RET TGO
        PLACE $200,$91          ; B
        LDA TL
        STA BB
        RET TGO
        PLACE $200,$A1          ; CC
        LDA TL
        CALL CCPUT
        RET TGO
        PLACE $200,$B1          ; DP
        LDA TL
        STA DPR
        RET TGO
        PLACE $200,$61          ; no register: nothing
        RET TGO
        PLACE $200,$71
        RET TGO
        PLACE $200,$C1
        RET TGO
        PLACE $200,$D1
        RET TGO
        PLACE $200,$E1
        RET TGO
        PLACE $200,$F1
        RET TGO

; ============================================================
;  The stacks. The four instructions take the registers that their mask says, in the 6809's order:
;  a push from PC down to CC, a pull from CC up to PC. A half of the mask with nothing in it is passed over at once
; ============================================================

; ---- Push the byte \2 on the stack \1, S or U: the stack moves down by 1 first, and the byte goes where it points
        MACRO PUSH8
        LDA #$FF
        ADDS \1L
        LDA #$FF
        ADCS \1H
        PLANT \1H,\1L
        LDA \2
        ATPLANT \1L
        STA M+
        ENDM
; ---- Push the pair \2H \2L on \1: the stack moves down by 2, and the high half goes where it points
        MACRO PUSH16
        LDA #$FE
        ADDS \1L
        LDA #$FF
        ADCS \1H
        PLANT \1H,\1L
        LDA \2H
        ATPLANT \1L
        STA M+
        LDA \2L
        ATPLANT \1L
        INM
        STA M+
        ENDM
; ---- Pull a byte from S into \1, and a pair into \1H \1L
        MACRO PULL8
        LDA SL+
        LMPA
        STA \1
        LDA #1
        ADDS SL
        LDA #0
        ADCS SH
        ENDM
        MACRO PULL16
        LDA SL+
        LMPA
        STA \1H
        ATPAIR SL
        INM
        LDA M+
        STA \1L
        LDA #2
        ADDS SL
        LDA #0
        ADCS SH
        ENDM
; ---- The same from U, which is one of the pairs that NXA counts up. (The last NXA is only for that. What it reads is not used)
        MACRO PULLU8
        LDA UL+
        LMPA
        STA \1
        NXA UL
        ENDM
        MACRO PULLU16
        LDA UL+
        LMPA
        STA \1H
        NXA UL
        STA \1L
        NXA UL
        ENDM

        LOOSE
PSHSR:  LDA MSK
        AND #$F0
        JZ  PSHS4               ; none of PC, U, Y and X
        LDA MSK
        JNN PSHS1
        PUSH16 S,PC
PSHS1:  LDA MSK
        AND #$40
        JZ  PSHS2
        PUSH16 S,U
PSHS2:  LDA MSK
        AND #$20
        JZ  PSHS3
        PUSH16 S,Y
PSHS3:  LDA MSK
        AND #$10
        JZ  PSHS4
        PUSH16 S,X
PSHS4:  LDA MSK
        AND #$0F
        JZ  PSHS8               ; none of DP, B, A and CC
        LDA MSK
        AND #8
        JZ  PSHS5
        PUSH8 S,DPR
PSHS5:  LDA MSK
        AND #4
        JZ  PSHS6
        PUSH8 S,BB
PSHS6:  LDA MSK
        AND #2
        JZ  PSHS7
        PUSH8 S,AA
PSHS7:  LDA MSK
        AND #1
        JZ  PSHS8
        CALL CCGET
        STA TB
        PUSH8 S,TB
PSHS8:  RET PSHSR
        LOOSE
PULSR:  LDA MSK
        AND #$0F
        JZ  PULS4               ; none of CC, A, B and DP
        LDA MSK
        AND #1
        JZ  PULS1
        PULL8 TB
        LDA TB
        CALL CCPUT
PULS1:  LDA MSK
        AND #2
        JZ  PULS2
        PULL8 AA
PULS2:  LDA MSK
        AND #4
        JZ  PULS3
        PULL8 BB
PULS3:  LDA MSK
        AND #8
        JZ  PULS4
        PULL8 DPR
PULS4:  LDA MSK
        AND #$F0
        JZ  PULS8               ; none of X, Y, U and PC
        LDA MSK
        AND #$10
        JZ  PULS5
        PULL16 X
PULS5:  LDA MSK
        AND #$20
        JZ  PULS6
        PULL16 Y
PULS6:  LDA MSK
        AND #$40
        JZ  PULS7
        PULL16 U
PULS7:  LDA MSK
        JNN PULS8
        PULL16 PC
PULS8:  RET PULSR
        LOOSE
PSHUR:  LDA MSK
        AND #$F0
        JZ  PSHU4               ; none of PC, S, Y and X
        LDA MSK
        JNN PSHU1
        PUSH16 U,PC
PSHU1:  LDA MSK
        AND #$40
        JZ  PSHU2
        PUSH16 U,S
PSHU2:  LDA MSK
        AND #$20
        JZ  PSHU3
        PUSH16 U,Y
PSHU3:  LDA MSK
        AND #$10
        JZ  PSHU4
        PUSH16 U,X
PSHU4:  LDA MSK
        AND #$0F
        JZ  PSHU8               ; none of DP, B, A and CC
        LDA MSK
        AND #8
        JZ  PSHU5
        PUSH8 U,DPR
PSHU5:  LDA MSK
        AND #4
        JZ  PSHU6
        PUSH8 U,BB
PSHU6:  LDA MSK
        AND #2
        JZ  PSHU7
        PUSH8 U,AA
PSHU7:  LDA MSK
        AND #1
        JZ  PSHU8
        CALL CCGET
        STA TB
        PUSH8 U,TB
PSHU8:  RET PSHUR
        LOOSE
PULUR:  LDA MSK
        AND #$0F
        JZ  PULU4               ; none of CC, A, B and DP
        LDA MSK
        AND #1
        JZ  PULU1
        PULLU8 TB
        LDA TB
        CALL CCPUT
PULU1:  LDA MSK
        AND #2
        JZ  PULU2
        PULLU8 AA
PULU2:  LDA MSK
        AND #4
        JZ  PULU3
        PULLU8 BB
PULU3:  LDA MSK
        AND #8
        JZ  PULU4
        PULLU8 DPR
PULU4:  LDA MSK
        AND #$F0
        JZ  PULU8               ; none of X, Y, S and PC
        LDA MSK
        AND #$10
        JZ  PULU5
        PULLU16 X
PULU5:  LDA MSK
        AND #$20
        JZ  PULU6
        PULLU16 Y
PULU6:  LDA MSK
        AND #$40
        JZ  PULU7
        PULLU16 S
PULU7:  LDA MSK
        JNN PULU8
        PULLU16 PC
PULU8:  RET PULUR

        PLACE $34               ; PSHS
        LDA M+
        STA MSK
        PCADD 2,PSHS0
PSHS0:  CALL PSHSR
        NEXT0
        PLACE $35               ; PULS
        LDA M+
        STA MSK
        PCADD 2,PULS0
PULS0:  CALL PULSR
        NEXT0
        PLACE $36               ; PSHU. D alone and X alone have short ways: a program that keeps a stack of
        LDA M+                  ;   numbers in U, as B8Script does, pushes and pulls little else
        STA MSK
        XOR #$06
        JZ  PSHU_D
        XOR #$16                ; ($06 XOR $10)
        JZ  PSHU_X
        PCADD 2,PSHU0
PSHU0:  CALL PSHUR
        NEXT0
        LOOSE WHOLE
PSHU_D: PUSH16 U,D
        NEXT 2
        LOOSE WHOLE
PSHU_X: PUSH16 U,X
        NEXT 2
        PLACE $37               ; PULU
        LDA M+
        STA MSK
        XOR #$06
        JZ  PULU_D
        XOR #$16
        JZ  PULU_X
        PCADD 2,PULU0
PULU0:  CALL PULUR
        NEXT0
        LOOSE WHOLE
PULU_D: PULLU16 D
        NEXT 2
        LOOSE WHOLE
PULU_X: PULLU16 X
        NEXT 2

; ---- SWI, SWI2 and SWI3: E on, everything pushed, and on at the vector. SWI turns I and F on too
        PLACE $3F               ; SWI
        PCADD 1,SWI1
SWI1:   CALL STACKALL
        LDA EFI
        OR  #$50
        STA EFI
        VECTOR FA
        NEXT0
        PLACE $10,$3F           ; SWI2
K10_3F: PCADD 1,SWI21
SWI21:  CALL STACKALL
        VECTOR F4
        NEXT0
        PLACE $200,$3F          ; SWI3
        PCADD 1,SWI31
SWI31:  CALL STACKALL
        VECTOR F2
        NEXT0
        LOOSE                   ; (PC is past the instruction already)
STACKALL: LDA EFI
        OR  #$80
        STA EFI
        STC MSK,#$FF
        CALL PSHSR
        RET STACKALL

        PLACE $3B               ; RTI: CC first, and the rest if E is on in it
        STC MSK,#1
        CALL PULSR
        STC MSK,#$80
        LDA EFI
        JNN RTI1
        STC MSK,#$FE
RTI1:   CALL PULSR
        NEXT0

        PLACE $3C               ; CWAI #: CC AND the byte, E on, and everything stacked. Nothing interrupts, so the
        LDA M+                  ;   6809 goes on as if an interrupt had come that only did RTI: S is as it was
        STA T2
        CALL CCGET
        AND T2
        CALL CCPUT
        PCADD 2,CWAI0
CWAI0:  CALL STACKALL
        LDA #12
        ADDS SL
        JNC CWAI1
        INC SH
CWAI1:  NEXT0

; ============================================================
;  The instructions that come in four modes: with what follows the code (#), direct (<), with a postbyte (,)
;  and extended (>). For each kind the codes' places come first, and then the pieces that a postbyte's place
;  goes on to, whose names end in _X. A direct instruction that stores, or works on two bytes, goes on there too
; ============================================================

; ---- A: the sums of A and a byte, in the four modes: #, <, the postbyte's, and >
        PLACE $80      ; SUBA #
SUBA_I:
        A_SUBA
        NEXT 2
        PLACE $90      ; SUBA <
        M_DIR
        JMP SUBA_I               ; the same as SUBA #, with MAR on the byte that it works on
        PLACE $A0      ; SUBA ,
        IDX SUBA_X
        PLACE $B0      ; SUBA >
        M_EXT
        A_SUBA
        NEXT 3
        PLACE $81      ; CMPA #
CMPA_I:
        A_CMPA
        NEXT 2
        PLACE $91      ; CMPA <
        M_DIR
        JMP CMPA_I               ; the same as CMPA #, with MAR on the byte that it works on
        PLACE $A1      ; CMPA ,
        IDX CMPA_X
        PLACE $B1      ; CMPA >
        M_EXT
        A_CMPA
        NEXT 3
        PLACE $82      ; SBCA #
SBCA_I:
        A_SBC AA
        NEXT 2
        PLACE $92      ; SBCA <
        M_DIR
        JMP SBCA_I               ; the same as SBCA #, with MAR on the byte that it works on
        PLACE $A2      ; SBCA ,
        IDX SBCA_X
        PLACE $B2      ; SBCA >
        M_EXT
        A_SBC AA
        NEXT 3
        PLACE $84      ; ANDA #
ANDA_I:
        A_AND AA
        NEXT 2
        PLACE $94      ; ANDA <
        M_DIR
        JMP ANDA_I               ; the same as ANDA #, with MAR on the byte that it works on
        PLACE $A4      ; ANDA ,
        IDX ANDA_X
        PLACE $B4      ; ANDA >
        M_EXT
        A_AND AA
        NEXT 3
        PLACE $85      ; BITA #
BITA_I:
        A_BIT AA
        NEXT 2
        PLACE $95      ; BITA <
        M_DIR
        JMP BITA_I               ; the same as BITA #, with MAR on the byte that it works on
        PLACE $A5      ; BITA ,
        IDX BITA_X
        PLACE $B5      ; BITA >
        M_EXT
        A_BIT AA
        NEXT 3
        PLACE $86      ; LDA #
LDA_I:
        A_LD AA
        NEXT 2
        PLACE $96      ; LDA <
        M_DIR
        JMP LDA_I               ; the same as LDA #, with MAR on the byte that it works on
        PLACE $A6      ; LDA ,
        IDX LDA_X
        PLACE $B6      ; LDA >
        M_EXT
        A_LD AA
        NEXT 3
        PLACE $88      ; EORA #
EORA_I:
        A_EOR AA
        NEXT 2
        PLACE $98      ; EORA <
        M_DIR
        JMP EORA_I               ; the same as EORA #, with MAR on the byte that it works on
        PLACE $A8      ; EORA ,
        IDX EORA_X
        PLACE $B8      ; EORA >
        M_EXT
        A_EOR AA
        NEXT 3
        PLACE $89      ; ADCA #
ADCA_I:
        A_ADC AA
        NEXT 2
        PLACE $99      ; ADCA <
        M_DIR
        JMP ADCA_I               ; the same as ADCA #, with MAR on the byte that it works on
        PLACE $A9      ; ADCA ,
        IDX ADCA_X
        PLACE $B9      ; ADCA >
        M_EXT
        A_ADC AA
        NEXT 3
        PLACE $8A      ; ORA #
ORA_I:
        A_OR AA
        NEXT 2
        PLACE $9A      ; ORA <
        M_DIR
        JMP ORA_I               ; the same as ORA #, with MAR on the byte that it works on
        PLACE $AA      ; ORA ,
        IDX ORA_X
        PLACE $BA      ; ORA >
        M_EXT
        A_OR AA
        NEXT 3
        PLACE $8B      ; ADDA #
ADDA_I:
        A_ADD AA
        NEXT 2
        PLACE $9B      ; ADDA <
        M_DIR
        JMP ADDA_I               ; the same as ADDA #, with MAR on the byte that it works on
        PLACE $AB      ; ADDA ,
        IDX ADDA_X
        PLACE $BB      ; ADDA >
        M_EXT
        A_ADD AA
        NEXT 3
        PLACE $87      ; STA #: no instruction
        JMP BAD
        PLACE $97      ; STA <
        E_DIR
        JMP STA_X
        PLACE $A7      ; STA ,
        IDX STA_X
        PLACE $B7      ; STA >
        E_EXT
        ST8 AA
        NEXT 3

; ---- B: the sums of B and a byte, in the four modes: #, <, the postbyte's, and >
        PLACE $C0      ; SUBB #
SUBB_I:
        A_SUB BB
        NEXT 2
        PLACE $D0      ; SUBB <
        M_DIR
        JMP SUBB_I               ; the same as SUBB #, with MAR on the byte that it works on
        PLACE $E0      ; SUBB ,
        IDX SUBB_X
        PLACE $F0      ; SUBB >
        M_EXT
        A_SUB BB
        NEXT 3
        PLACE $C1      ; CMPB #
CMPB_I:
        A_CMP BB
        NEXT 2
        PLACE $D1      ; CMPB <
        M_DIR
        JMP CMPB_I               ; the same as CMPB #, with MAR on the byte that it works on
        PLACE $E1      ; CMPB ,
        IDX CMPB_X
        PLACE $F1      ; CMPB >
        M_EXT
        A_CMP BB
        NEXT 3
        PLACE $C2      ; SBCB #
SBCB_I:
        A_SBC BB
        NEXT 2
        PLACE $D2      ; SBCB <
        M_DIR
        JMP SBCB_I               ; the same as SBCB #, with MAR on the byte that it works on
        PLACE $E2      ; SBCB ,
        IDX SBCB_X
        PLACE $F2      ; SBCB >
        M_EXT
        A_SBC BB
        NEXT 3
        PLACE $C4      ; ANDB #
ANDB_I:
        A_AND BB
        NEXT 2
        PLACE $D4      ; ANDB <
        M_DIR
        JMP ANDB_I               ; the same as ANDB #, with MAR on the byte that it works on
        PLACE $E4      ; ANDB ,
        IDX ANDB_X
        PLACE $F4      ; ANDB >
        M_EXT
        A_AND BB
        NEXT 3
        PLACE $C5      ; BITB #
BITB_I:
        A_BIT BB
        NEXT 2
        PLACE $D5      ; BITB <
        M_DIR
        JMP BITB_I               ; the same as BITB #, with MAR on the byte that it works on
        PLACE $E5      ; BITB ,
        IDX BITB_X
        PLACE $F5      ; BITB >
        M_EXT
        A_BIT BB
        NEXT 3
        PLACE $C6      ; LDB #
LDB_I:
        A_LD BB
        NEXT 2
        PLACE $D6      ; LDB <
        M_DIR
        JMP LDB_I               ; the same as LDB #, with MAR on the byte that it works on
        PLACE $E6      ; LDB ,
        IDX LDB_X
        PLACE $F6      ; LDB >
        M_EXT
        A_LD BB
        NEXT 3
        PLACE $C8      ; EORB #
EORB_I:
        A_EOR BB
        NEXT 2
        PLACE $D8      ; EORB <
        M_DIR
        JMP EORB_I               ; the same as EORB #, with MAR on the byte that it works on
        PLACE $E8      ; EORB ,
        IDX EORB_X
        PLACE $F8      ; EORB >
        M_EXT
        A_EOR BB
        NEXT 3
        PLACE $C9      ; ADCB #
ADCB_I:
        A_ADC BB
        NEXT 2
        PLACE $D9      ; ADCB <
        M_DIR
        JMP ADCB_I               ; the same as ADCB #, with MAR on the byte that it works on
        PLACE $E9      ; ADCB ,
        IDX ADCB_X
        PLACE $F9      ; ADCB >
        M_EXT
        A_ADC BB
        NEXT 3
        PLACE $CA      ; ORB #
ORB_I:
        A_OR BB
        NEXT 2
        PLACE $DA      ; ORB <
        M_DIR
        JMP ORB_I               ; the same as ORB #, with MAR on the byte that it works on
        PLACE $EA      ; ORB ,
        IDX ORB_X
        PLACE $FA      ; ORB >
        M_EXT
        A_OR BB
        NEXT 3
        PLACE $CB      ; ADDB #
ADDB_I:
        A_ADD BB
        NEXT 2
        PLACE $DB      ; ADDB <
        M_DIR
        JMP ADDB_I               ; the same as ADDB #, with MAR on the byte that it works on
        PLACE $EB      ; ADDB ,
        IDX ADDB_X
        PLACE $FB      ; ADDB >
        M_EXT
        A_ADD BB
        NEXT 3
        PLACE $C7      ; STB #: no instruction
        JMP BAD
        PLACE $D7      ; STB <
        E_DIR
        JMP STB_X
        PLACE $E7      ; STB ,
        IDX STB_X
        PLACE $F7      ; STB >
        E_EXT
        ST8 BB
        NEXT 3

; ---- the same with the postbyte's address, which its mode has handed over: see AT_EA
        LOOSE WHOLE
SUBA_X:
        AT_EA
        A_SUBA
        NEXT 2
        LOOSE WHOLE
CMPA_X:
        AT_EA
        A_CMPA
        NEXT 2
        LOOSE
SBCA_X:
        AT_EA
        A_SBC AA
        NEXT 2
        LOOSE WHOLE
ANDA_X:
        AT_EA
        A_AND AA
        NEXT 2
        LOOSE
BITA_X:
        AT_EA
        A_BIT AA
        NEXT 2
        LOOSE WHOLE
LDA_X:
        AT_EA
        A_LD AA
        NEXT 2
        LOOSE
EORA_X:
        AT_EA
        A_EOR AA
        NEXT 2
        LOOSE WHOLE
ADCA_X:
        AT_EA
        A_ADC AA
        NEXT 2
        LOOSE WHOLE
ORA_X:
        AT_EA
        A_OR AA
        NEXT 2
        LOOSE WHOLE
ADDA_X:
        AT_EA
        A_ADD AA
        NEXT 2
        LOOSE WHOLE
STA_X:
        ST8 AA
        NEXT 2
        LOOSE WHOLE
SUBB_X:
        AT_EA
        A_SUB BB
        NEXT 2
        LOOSE WHOLE
CMPB_X:
        AT_EA
        A_CMP BB
        NEXT 2
        LOOSE
SBCB_X:
        AT_EA
        A_SBC BB
        NEXT 2
        LOOSE WHOLE
ANDB_X:
        AT_EA
        A_AND BB
        NEXT 2
        LOOSE
BITB_X:
        AT_EA
        A_BIT BB
        NEXT 2
        LOOSE WHOLE
LDB_X:
        AT_EA
        A_LD BB
        NEXT 2
        LOOSE
EORB_X:
        AT_EA
        A_EOR BB
        NEXT 2
        LOOSE WHOLE
ADCB_X:
        AT_EA
        A_ADC BB
        NEXT 2
        LOOSE WHOLE
ORB_X:
        AT_EA
        A_OR BB
        NEXT 2
        LOOSE WHOLE
ADDB_X:
        AT_EA
        A_ADD BB
        NEXT 2
        LOOSE WHOLE
STB_X:
        ST8 BB
        NEXT 2

; ---- The sums of 16 bits: D, X and U
        PLACE $83      ; SUBD #
        I16 O
SUBD_Q:
        Q_SUB16 D
        NEXT 3
        PLACE $93      ; SUBD <
        E_DIR
        JMP SUBD_X
        PLACE $A3      ; SUBD ,
        IDX SUBD_X
        PLACE $B3      ; SUBD >
        E_EXT
        R16 O
        JMP SUBD_Q               ; the rest is SUBD #'s
        PLACE $C3      ; ADDD #
        I16 P
ADDD_Q:
        Q_ADD16
        NEXT 3
        PLACE $D3      ; ADDD <
        E_DIR
        JMP ADDD_X
        PLACE $E3      ; ADDD ,
        IDX ADDD_X
        PLACE $F3      ; ADDD >
        E_EXT
        R16 P
        JMP ADDD_Q               ; the rest is ADDD #'s
        PLACE $8C      ; CMPX #
        I16 O
CMPX_Q:
        Q_CMP16 X
        NEXT 3
        PLACE $9C      ; CMPX <
        E_DIR
        JMP CMPX_X
        PLACE $AC      ; CMPX ,
        IDX CMPX_X
        PLACE $BC      ; CMPX >
        E_EXT
        R16 O
        JMP CMPX_Q               ; the rest is CMPX #'s
        PLACE $CC      ; LDD #
        LD16I D
        NEXT 3
        PLACE $DC      ; LDD <
        E_DIR
        JMP LDD_X
        PLACE $EC      ; LDD ,
        IDX LDD_X
        PLACE $FC      ; LDD >
        E_EXT
        LD16 D
        NEXT 3
        PLACE $8E      ; LDX #
        LD16I X
        NEXT 3
        PLACE $9E      ; LDX <
        E_DIR
        JMP LDX_X
        PLACE $AE      ; LDX ,
        IDX LDX_X
        PLACE $BE      ; LDX >
        E_EXT
        LD16 X
        NEXT 3
        PLACE $CE      ; LDU #
        LD16I U
        NEXT 3
        PLACE $DE      ; LDU <
        E_DIR
        JMP LDU_X
        PLACE $EE      ; LDU ,
        IDX LDU_X
        PLACE $FE      ; LDU >
        E_EXT
        LD16 U
        NEXT 3
        PLACE $CD      ; STD #: no instruction
        JMP BAD
        PLACE $DD      ; STD <
        E_DIR
        JMP STD_X
        PLACE $ED      ; STD ,
        IDX STD_X
        PLACE $FD      ; STD >
        E_EXT
        ST16 D
        NEXT 3
        PLACE $8F      ; STX #: no instruction
        JMP BAD
        PLACE $9F      ; STX <
        E_DIR
        JMP STX_X
        PLACE $AF      ; STX ,
        IDX STX_X
        PLACE $BF      ; STX >
        E_EXT
        ST16 X
        NEXT 3
        PLACE $CF      ; STU #: no instruction
        JMP BAD
        PLACE $DF      ; STU <
        E_DIR
        JMP STU_X
        PLACE $EF      ; STU ,
        IDX STU_X
        PLACE $FF      ; STU >
        E_EXT
        ST16 U
        NEXT 3

; ---- After $10: D, Y and S. (PC is on the code after $10, and MAR was lost on the way here)
        PLACE $10,$83 ; CMPD #
K10_83:
        ATCODE1
        I16 O
CMPD_Q:
        Q_CMP16 D
        NEXT 3
        PLACE $10,$93 ; CMPD <
K10_93:
        ATCODE1
        E_DIR
        JMP CMPD_X
        PLACE $10,$A3 ; CMPD ,
K10_A3:
        IDX2 CMPD_X
        PLACE $10,$B3 ; CMPD >
K10_B3:
        ATCODE1
        E_EXT
        R16 O
        JMP CMPD_Q               ; the rest is CMPD #'s
        PLACE $10,$8C ; CMPY #
K10_8C:
        ATCODE1
        I16 O
CMPY_Q:
        Q_CMP16 Y
        NEXT 3
        PLACE $10,$9C ; CMPY <
K10_9C:
        ATCODE1
        E_DIR
        JMP CMPY_X
        PLACE $10,$AC ; CMPY ,
K10_AC:
        IDX2 CMPY_X
        PLACE $10,$BC ; CMPY >
K10_BC:
        ATCODE1
        E_EXT
        R16 O
        JMP CMPY_Q               ; the rest is CMPY #'s
        PLACE $10,$8E ; LDY #
K10_8E:
        ATCODE1
        LD16I Y
        NEXT 3
        PLACE $10,$9E ; LDY <
K10_9E:
        ATCODE1
        E_DIR
        JMP LDY_X
        PLACE $10,$AE ; LDY ,
K10_AE:
        IDX2 LDY_X
        PLACE $10,$BE ; LDY >
K10_BE:
        ATCODE1
        E_EXT
        LD16 Y
        NEXT 3
        PLACE $10,$9F ; STY <
K10_9F:
        ATCODE1
        E_DIR
        JMP STY_X
        PLACE $10,$AF ; STY ,
K10_AF:
        IDX2 STY_X
        PLACE $10,$BF ; STY >
K10_BF:
        ATCODE1
        E_EXT
        ST16 Y
        NEXT 3
        PLACE $10,$CE ; LDS #
K10_CE:
        ATCODE1
        LD16I S
        NEXT 3
        PLACE $10,$DE ; LDS <
K10_DE:
        ATCODE1
        E_DIR
        JMP LDS_X
        PLACE $10,$EE ; LDS ,
K10_EE:
        IDX2 LDS_X
        PLACE $10,$FE ; LDS >
K10_FE:
        ATCODE1
        E_EXT
        LD16 S
        NEXT 3
        PLACE $10,$DF ; STS <
K10_DF:
        ATCODE1
        E_DIR
        JMP STS_X
        PLACE $10,$EF ; STS ,
K10_EF:
        IDX2 STS_X
        PLACE $10,$FF ; STS >
K10_FF:
        ATCODE1
        E_EXT
        ST16 S
        NEXT 3

; ---- After $11: U and S. Their places are in the small table, with TFR's registers
        PLACE $200,$83 ; CMPU #
        ATCODE1
        I16 O
CMPU_Q:
        Q_CMP16 U
        NEXT 3
        PLACE $200,$93 ; CMPU <
        ATCODE1
        E_DIR
        JMP CMPU_X
        PLACE $200,$A3 ; CMPU ,
        IDX2 CMPU_X
        PLACE $200,$B3 ; CMPU >
        ATCODE1
        E_EXT
        R16 O
        JMP CMPU_Q               ; the rest is CMPU #'s
        PLACE $200,$8C ; CMPS #
        ATCODE1
        I16 O
CMPS_Q:
        Q_CMP16 S
        NEXT 3
        PLACE $200,$9C ; CMPS <
        ATCODE1
        E_DIR
        JMP CMPS_X
        PLACE $200,$AC ; CMPS ,
        IDX2 CMPS_X
        PLACE $200,$BC ; CMPS >
        ATCODE1
        E_EXT
        R16 O
        JMP CMPS_Q               ; the rest is CMPS #'s

; ---- the same with the postbyte's address
        LOOSE WHOLE
SUBD_X:
        R16 O
        Q_SUB16 D
        NEXT 2
        LOOSE WHOLE
ADDD_X:
        R16 P
        Q_ADD16
        NEXT 2
        LOOSE WHOLE
CMPX_X:
        R16 O
        Q_CMP16 X
        NEXT 2
        LOOSE WHOLE
LDD_X:
        LD16 D
        NEXT 2
        LOOSE WHOLE
LDX_X:
        LD16 X
        NEXT 2
        LOOSE WHOLE
LDU_X:
        LD16 U
        NEXT 2
        LOOSE WHOLE
STD_X:
        ST16 D
        NEXT 2
        LOOSE WHOLE
STX_X:
        ST16 X
        NEXT 2
        LOOSE WHOLE
STU_X:
        ST16 U
        NEXT 2
        LOOSE WHOLE
CMPD_X:
        R16 O
        Q_CMP16 D
        NEXT 2
        LOOSE
CMPY_X:
        R16 O
        Q_CMP16 Y
        NEXT 2
        LOOSE WHOLE
LDY_X:
        LD16 Y
        NEXT 2
        LOOSE WHOLE
STY_X:
        ST16 Y
        NEXT 2
        LOOSE
LDS_X:
        LD16 S
        NEXT 2
        LOOSE
STS_X:
        ST16 S
        NEXT 2
        LOOSE
CMPU_X:
        R16 O
        Q_CMP16 U
        NEXT 2
        LOOSE
CMPS_X:
        R16 O
        Q_CMP16 S
        NEXT 2

; ---- On one byte in memory, in three modes: <, the postbyte's, and >
        PLACE $00      ; NEG <
        LDA LCR
        JZ  COLD                ; (the machine is just reset: LCR is 0 only then)
        LDA PCL+
        LMPA                    ; the code that is being done. If it is not $00, this is the postbyte $FF,
        JNZ MX16I               ;   whose place is the ROM's last byte and runs on into this one
        E_DIR
        JMP NEG_X
        PLACE $60      ; NEG ,
        IDX NEG_X
        PLACE $70      ; NEG >
        E_EXT
        RMW NEG
        NEXT 3
        PLACE $03      ; COM <
        E_DIR
        JMP COM_X
        PLACE $63      ; COM ,
        IDX COM_X
        PLACE $73      ; COM >
        E_EXT
        RMW COM
        NEXT 3
        PLACE $04      ; LSR <
        E_DIR
        JMP LSR_X
        PLACE $64      ; LSR ,
        IDX LSR_X
        PLACE $74      ; LSR >
        E_EXT
        RMW LSR
        NEXT 3
        PLACE $06      ; ROR <
        E_DIR
        JMP ROR_X
        PLACE $66      ; ROR ,
        IDX ROR_X
        PLACE $76      ; ROR >
        E_EXT
        RMWC ROR
        NEXT 3
        PLACE $07      ; ASR <
        E_DIR
        JMP ASR_X
        PLACE $67      ; ASR ,
        IDX ASR_X
        PLACE $77      ; ASR >
        E_EXT
        RMW ASR
        NEXT 3
        PLACE $08      ; ASL <
        E_DIR
        JMP ASL_X
        PLACE $68      ; ASL ,
        IDX ASL_X
        PLACE $78      ; ASL >
        E_EXT
        RMW ASL
        NEXT 3
        PLACE $09      ; ROL <
        E_DIR
        JMP ROL_X
        PLACE $69      ; ROL ,
        IDX ROL_X
        PLACE $79      ; ROL >
        E_EXT
        RMWC ROL
        NEXT 3
        PLACE $0A      ; DEC <
        M_DIR
        DEC M+
        DEC_FL
        NEXT 2
        PLACE $6A      ; DEC ,
        IDX DEC_X
        PLACE $7A      ; DEC >
        M_EXT
        DEC M+
        DEC_FL
        NEXT 3
        PLACE $0C      ; INC <
        M_DIR
        INC M+
        INC_FL
        NEXT 2
        PLACE $6C      ; INC ,
        IDX INC_X
        PLACE $7C      ; INC >
        M_EXT
        INC M+
        INC_FL
        NEXT 3
        PLACE $0D      ; TST <
        LDA M+                  ; (M_DIR, and A = the byte there)
        LDM DPR
        LMPA
        NZV0
        NEXT 2
        PLACE $6D      ; TST ,
        IDX TST_X
        PLACE $7D      ; TST >
        M_EXT
        LDA M+
        NZV0
        NEXT 3
        PLACE $0F      ; CLR <
        M_DIR
        STI #0
        CLR_FL
        NEXT 2
        PLACE $6F      ; CLR ,
        IDX CLR_X
        PLACE $7F      ; CLR >
        M_EXT
        STI #0
        CLR_FL
        NEXT 3
        PLACE $0E      ; JMP <
        LDA M+
        STA PCL
        LDA DPR
        STA PCH
        NEXT0
        PLACE $6E      ; JMP ,
        IDX JMP_X
        PLACE $7E      ; JMP >
        INM
        LDA M+                  ; the low byte first, which is the second of the two
        STA EL
        ATCODE1
        LDA M+
        JMP JMP_X
        LOOSE WHOLE
JMP_X:  STA PCH                 ; PC = the address handed over, and on there
        LDA EL
        STA PCL+                ; (MAR is on PCH now)
        LMPD

; ---- the same with the postbyte's address
        LOOSE WHOLE
NEG_X:
        RMW NEG
        NEXT 2
        LOOSE WHOLE
COM_X:
        RMW COM
        NEXT 2
        LOOSE WHOLE
LSR_X:
        RMW LSR
        NEXT 2
        LOOSE WHOLE
ROR_X:
        RMWC ROR
        NEXT 2
        LOOSE
ASR_X:
        RMW ASR
        NEXT 2
        LOOSE WHOLE
ASL_X:
        RMW ASL
        NEXT 2
        LOOSE WHOLE
ROL_X:
        RMWC ROL
        NEXT 2
        LOOSE WHOLE
DEC_X:
        AT_EA
        DEC M+
        DEC_FL
        NEXT 2
        LOOSE WHOLE
INC_X:
        AT_EA
        INC M+
        INC_FL
        NEXT 2
        LOOSE WHOLE
TST_X:
        AT_EA
        LDA M+
        NZV0
        NEXT 2
        LOOSE WHOLE
CLR_X:
        AT_EA
        STI #0
        CLR_FL
        NEXT 2

; ---- On A and on B
        PLACE $40      ; NEGA
        UNA AA,NEG
        NEXT1
        PLACE $43      ; COMA
        UNA AA,COM
        NEXT1
        PLACE $44      ; LSRA
        UNA AA,LSR
        NEXT1
        PLACE $46      ; RORA
        UNAC AA,ROR
        NEXT1
        PLACE $47      ; ASRA
        UNA AA,ASR
        NEXT1
        PLACE $48      ; ASLA
        UNA AA,ASL
        NEXT1
        PLACE $49      ; ROLA
        UNAC AA,ROL
        NEXT1
        PLACE $4A      ; DECA
        DEC AA
        DEC_FL
        NEXT1
        PLACE $4C      ; INCA
        INC AA
        INC_FL
        NEXT1
        PLACE $4D      ; TSTA
        LDA AA
        NZV0
        NEXT1
        PLACE $4F      ; CLRA
        STC AA,#0
        CLR_FL
        NEXT1
        PLACE $50      ; NEGB
        UNA BB,NEG
        NEXT1
        PLACE $53      ; COMB
        UNA BB,COM
        NEXT1
        PLACE $54      ; LSRB
        UNA BB,LSR
        NEXT1
        PLACE $56      ; RORB
        UNAC BB,ROR
        NEXT1
        PLACE $57      ; ASRB
        UNA BB,ASR
        NEXT1
        PLACE $58      ; ASLB
        UNA BB,ASL
        NEXT1
        PLACE $59      ; ROLB
        UNAC BB,ROL
        NEXT1
        PLACE $5A      ; DECB
        DEC BB
        DEC_FL
        NEXT1
        PLACE $5C      ; INCB
        INC BB
        INC_FL
        NEXT1
        PLACE $5D      ; TSTB
        LDA BB
        NZV0
        NEXT1
        PLACE $5F      ; CLRB
        STC BB,#0
        CLR_FL
        NEXT1

; ---- The codes that are no instruction
        PLACE $02      ; no instruction
        JMP BAD
        PLACE $05      ; no instruction
        JMP BAD
        PLACE $0B      ; no instruction
        JMP BAD
        PLACE $14      ; no instruction
        JMP BAD
        PLACE $15      ; no instruction
        JMP BAD
        PLACE $18      ; no instruction
        JMP BAD
        PLACE $1B      ; no instruction
        JMP BAD
        PLACE $38      ; no instruction
        JMP BAD
        PLACE $3E      ; no instruction
        JMP BAD
        PLACE $41      ; no instruction
        JMP BAD
        PLACE $42      ; no instruction
        JMP BAD
        PLACE $45      ; no instruction
        JMP BAD
        PLACE $4B      ; no instruction
        JMP BAD
        PLACE $4E      ; no instruction
        JMP BAD
        PLACE $51      ; no instruction
        JMP BAD
        PLACE $52      ; no instruction
        JMP BAD
        PLACE $55      ; no instruction
        JMP BAD
        PLACE $5B      ; no instruction
        JMP BAD
        PLACE $5E      ; no instruction
        JMP BAD
        PLACE $61      ; no instruction
        JMP BAD
        PLACE $62      ; no instruction
        JMP BAD
        PLACE $65      ; no instruction
        JMP BAD
        PLACE $6B      ; no instruction
        JMP BAD
        PLACE $71      ; no instruction
        JMP BAD
        PLACE $72      ; no instruction
        JMP BAD
        PLACE $75      ; no instruction
        JMP BAD
        PLACE $7B      ; no instruction
        JMP BAD

; ============================================================
;  The code $01: a call to this ROM. The byte after it says which, and it is 2 bytes long.
;  The calls are in the small table, 16 codes apart: the call s at the code s times 16 + 2 there
; ============================================================

        PLACE $01
        LDA M+
        AND #$0F
        ADD A
        ADD A
        ADD A
        ADD A
        OR  #2
        STA JL
        STC JH,#$25             ; (a code that ends in 2 is in page 2 XOR $27 of the small table)
        RET J

        PLACE $200,$02          ; 0: send A
        JMP SOUT
        PLACE $200,$12          ; 1: wait for a character, and put it in A
        JMP KEYWAIT
        PLACE $200,$22          ; 2: Z off if a character has come, and on if not
        JMP SSTAT
        PLACE $200,$32          ; 3: wait for a character, put it in A, and send it back
        JMP INCHE
        PLACE $200,$42          ; 4: FLEX's READ
        JMP DREAD
        PLACE $200,$52          ; 5: WRITE
        JMP DWRITE
        PLACE $200,$62          ; 6: nothing to do: VERIFY, INIT and SEEK
        JMP DOK
        PLACE $200,$72          ; 7: DRIVE and RESTORE
        JMP DDRIVE
        PLACE $200,$82          ; 8: WARM
        JMP DWARM
        PLACE $200,$92          ; 9: CHKRDY and QUICK
        JMP DREADY
        PLACE $200,$A2          ; 10: FLEX's loader, the bytes of a record: at $D1D4, put there by FPATCH
        JMP LDLOOP
        PLACE $200,$B2          ; 11: FLEX's FMS, at $D47B: the next byte of a file, put there by FPATCH
        JMP FMSGO
        PLACE $200,$C2
        JMP BAD
        PLACE $200,$D2
        JMP BAD
        PLACE $200,$E2
        JMP BAD
        PLACE $200,$F2          ; 15: stop the machine. The end of a test
        JMP HALT

        LOOSE
SOUT:   LDA LSR
        AND #$20
        JZ  SOUT
        LDA AA
        STA RBR
        NEXT 2
        LOOSE
KEYWAIT: CALL KEYIN
        STA AA
        NEXT 2

; ---- Reading a file under FLEX: the calls 10 and 11. FLEX's own code reads a file a byte at a time, and each
;      byte goes through about 30 of its instructions, 2,600 steps here: the FMS's way in at $D47B, which
;      looks at what the FCB asks for, and $D5B5 and $D5F6, which take the byte out of the sector in hand. Writing
;      is the same, by $D6D0, $D715 and $D57E. A FLEX program is loaded by the same code, the loader at $D1A4, a
;      byte at a time. FPATCH, when FLEX is loaded, puts the call 11 at the start of the FMS and the call 10 into
;      the loader's loop, and these do the usual case themselves: a byte of the sector in hand, read or written.
;      Anything else (the end of a sector, an error, a byte that FLEX's text files treat on their own) they leave
;      to FLEX's code, which goes on as if they were not there.
;      What they leave in the registers and in memory is what FLEX's code would leave, but for memory below S,
;      where FLEX's own code would have left its ways back and the registers that it kept.

; ---- EL and EH = the address of the FCB, in WL and WH, + \1
        MACRO W_AT
        LDA #\1
        ADD WL
        STA EL
        LDA #0
        ADC WH
        STA EH
        ENDM

; ---- FBYTE: the next byte of the file whose FCB is at WL and WH, read as FLEX's FMS reads it, if it is a byte of
;      the sector in hand, or, if the file is open to write, AA written into the sector in hand. Then A = 1,
;      TB = the byte, and the FCB and FLEX's cells are as FLEX's code leaves them.
;      In any other case A = 0, and nothing has been changed. The FCB, as FLEX's manual has it:
;        0  what FLEX is asked to do: 0 is "the next byte"     1  an error, which FLEX clears here
;        2  1 if the file is open to read, 2 to write             34 where the next byte is in the sector: 0 when none is
;                                                                   left to read, 4 when the sector written is full
;        59 0 for a text file; for a 9 and its count, how many spaces are still to come; $FF for a binary file
;        64 the sector's 256 bytes. And FLEX's cell $CCFC is not 0 when it has a printer's spooler to call
        LOOSE
FBYTE:  LML #$FC,#$CC           ; $CCFC
        LDA M+
        JNZ FBNO
        LDA WL
        INM
        LMPA                    ; 0: the next byte
        JNZ FBNO
        LDA M+                  ; (1)
        LDA M+                  ; 2: open to read, or to write
        XOR #2
        JZ  FWRITE
        XOR #3                  ; (2 XOR 1)
        JNZ FBNO
        W_AT 59
        LDA EL+
        LMPA
        STA T1
        JN  FBSECT              ; a binary file: the next byte, whatever it is
        JZ  FBSECT              ; a text file: the next byte, unless FLEX has something to do with it
        PLANT EH,EL             ; spaces still to come: one less, and a space
        LDA T1
        SUB #1
        ATPLANT EL
        STA M+
        STC TB,#$20
        JMP FBYES
        LOOSE
FBSECT: W_AT 34
        LDA EL+
        LMPA
        JZ  FBNO                ; the sector is used up: FLEX reads the next one
        STA T2
        ADD #64                 ; the byte is at the FCB + 64 + that
        STA TL
        LDA #0
        ADC #0
        STA TH
        LDA TL
        ADD WL
        STA EL
        LDA TH
        ADC WH
        STA EH
        LDA EL+
        LMPA
        STA TB
        LDA T1
        JN  FBTAKE
        LDA TB                  ; in a text file FLEX passes over 0 and $18, and 9 is spaces, with their count after it
        JZ  FBNO
        XOR #9
        JZ  FBNO
        XOR #$11                ; (9 XOR $18)
        JZ  FBNO
FBTAKE: W_AT 34                 ; the next byte's place, one on
        PLANT EH,EL
        LDA T2
        ADD #1
        ATPLANT EL
        STA M+
        JMP FBYES
; ---- A byte written, AA, as FLEX's code at $D6D0, $D715 and $D57E writes it, if it goes into the sector in hand.
;      In a text file, a space is FLEX's to do: it counts them
        LOOSE
FWRITE: LDA AA
        STA TB
        W_AT 59
        LDA EL+
        LMPA
        JN  FWBYTE              ; a binary file: any byte
        JNZ FBNO                ; spaces being counted
        LDA TB
        XOR #$20
        JZ  FBNO
FWBYTE: W_AT 34
        LDA EL+
        LMPA
        STA T2
        XOR #4                  ; 4: the sector is full, and FLEX writes it out and starts the next
        JZ  FBNO
        LDA T2                  ; the byte goes to the FCB + 64 + that
        ADD #64
        STA TL
        LDA #0
        ADC #0
        STA TH
        LDA TL
        ADD WL
        STA EL
        LDA TH
        ADC WH
        STA EH
        PLANT EH,EL
        LDA TB
        ATPLANT EL
        STA M+
        W_AT 34                 ; the next byte's place, one on: after the sector's last byte, 4
        PLANT EH,EL
        LDA T2
        ADD #1
        JNZ FW1
        LDA #4
FW1:    ATPLANT EL
        STA M+
FBYES:  W_AT 1                  ; no error
        PLANT EH,EL
        LDA #0
        ATPLANT EL
        STA M+
        LDA WH                  ; and FLEX's cell $D40B: the FCB it is working on, high byte first
        LML #$0B,#$D4
        STA M+
        LDA WL
        LML #$0C,#$D4
        STA M+
        LDA #1
        RET FBYTE
        LOOSE
FBNO:   LDA #0
        RET FBYTE

; ---- 11: in place of TST $CCFC, the first instruction of FLEX's FMS at $D47B. X is the FCB. A byte of a file
;      that is open to read comes back in A, or A is written to a file open to write, with N, Z, V and C as FLEX's
;      FMS leaves them after a byte: CLRB, Z on. B and Y are as they were. Anything else: the TST, and FLEX's own
;      code from $D47E
        LOOSE
FMSGO:  LDA XL
        STA WL
        LDA XH
        STA WH
        CALL FBYTE
        JZ  FMSOWN
        LDA TB
        STA AA
        STC NF,#0,#0            ; N off, Z on
        STC VF,#0,#0            ; V off, C off
        JMP RTSGO               ; and back to whoever called the FMS
        LOOSE
FMSOWN: LML #$FC,#$CC
        LDA M+
        NZV0
        STC PCL,#$7E,#$D4
        NEXT0

; ---- 10: in place of BSR $D1E3, in FLEX's loader at $D1D4. The loop there is:
;        D1D4 BSR $D1E3     the next byte, from the FCB at $C840          D1DB STX $CC3D
;        D1D6 LDX $CC3D     where it goes                                 D1DE DECB          B: how many are left
;        D1D9 STA ,X+                                                     D1DF BNE $D1D4
;      Here it goes round for every byte of the record that FBYTE can get, and ends at $D1E1 when B is 0.
;      A byte that FBYTE cannot get, or one that goes into S's page or the page below it, is left to FLEX: the BSR
;      is done as a 6809 does it, and FLEX's loop goes on from $D1D6 and comes back here. And after a byte stored at
;      $D000 or above, where FLEX's code is, the loop goes on from $D1D4 by DISP, in case the byte changed it
        LOOSE
LDLOOP: LML #$3D,#$CC           ; FLEX's cell $CC3D: where the byte goes, high byte first
        LDA M+
        STA EH
        XOR SH                  ; in S's page?
        JZ  LDOWN
        LDA EH
        ADD #1
        XOR SH                  ; or the page below?
        JZ  LDOWN
        STC WL,#$40,#$C8
        CALL FBYTE
        JZ  LDOWN
        LML #$3D,#$CC
        LDA M+
        STA EH
        STA TS                  ; (its page, for the end)
        LML #$3E,#$CC
        LDA M+
        STA EL
        PLANT EH,EL             ; STA ,X+
        LDA TB
        ATPLANT EL
        STA M+
        STA AA
        INC EL
        JNZ LDL1
        INC EH
LDL1:   LDA EH                  ; STX $CC3D
        LML #$3D,#$CC
        STA M+
        STA XH
        LDA EL
        LML #$3E,#$CC
        STA M+
        STA XL
        LDA BB                  ; DECB, and the C that the byte came with: off
        STA T1
        DEC BB
        STA NF
        STA ZF
        STC VF,#0,#0
        LDA T1
        XOR #$80
        JNZ LDL2
        STC VF,#$80             ; (B was $80)
LDL2:   LDA BB
        JZ  LDEND
        LDA TS
        SUB #$D0
        JC  LDLOOP              ; below $D000: the next byte
        STC PCL,#$D4,#$D1
        NEXT0
        LOOSE
LDEND:  STC PCL,#$E1,#$D1       ; BRA $D1A4: the next record
        NEXT0
        LOOSE
LDOWN:  PCADD 2,LDOWN1          ; BSR $D1E3, from $D1D4: $D1D6 is where to come back to
LDOWN1: SDOWN2 LDOWN2
LDOWN2: PUSHPC
        STC PCL,#$E3,#$D1
        NEXT0

; ---- A = the next character from the terminal, with its top bit 0. It waits for one
        LOOSE
KEYIN:  STTYPED KEYGOT          ; (a number on the page at the start types)
KEYIN1: LDA LSR
        AND #1
        JZ  KEYIN1
        LDA RBR
        STFIRST                 ; (only the very first key after power-on or reset is looked at)
        AND #$7F
KEYGOT: RET KEYIN
        LOOSE
SSTAT:  LDA LSR
        AND #1
        STA ZF
        NEXT 2

; ============================================================
;  A code that is no instruction. The ROM says where it was, and stops
; ============================================================

        LOOSE
BAD:    AT  SDBUF
        TEXT "\r\nBad code at \0"
BADAT:  CALL SAY
        LDA PCH
        CALL HEX2
        LDA PCL
        CALL HEX2
        JMP HALT
        LOOSE
BADPB:  PCADD 1,BADPB1          ; (to the postbyte)
BADPB1: AT  SDBUF
        TEXT "\r\nBad postbyte at \0"
        JMP BADAT
        LOOSE
HALT:   JMP HALT

; ---- send the text in SDBUF, to the 0 at its end
        LOOSE
SAY:    STC BL,#0
SAY1:   LML BL,#>SDBUF
        LDA M+
        JZ  SAY3
        STA OUTB
SAY2:   LDA LSR
        AND #$20
        JZ  SAY2
        LDA OUTB
        STA RBR
        INC BL
        JMP SAY1
        LOOSE
SAY3:   RET SAY

; ---- send A as two hex digits
        LOOSE
HEX2:   STA T2
        SHR A
        SHR A
        SHR A
        SHR A
        AND #$0F
        CALL HEXD
        LDA T2
        AND #$0F
        CALL HEXD
        RET HEX2
        LOOSE
HEXD:   ADD #$F6                ; 10 up carries:
        JC  HEXD1
        ADD #$F9                ;   ('0' - 'A' + 10)
HEXD1:  ADD #'A'
        STA OUTB
HEXD2:  LDA LSR
        AND #$20
        JZ  HEXD2
        LDA OUTB
        STA RBR
        RET HEXD

; ============================================================
;  FLEX's two packages: the terminal and the disks
;
;  FLEX finds its terminal through a table of addresses at $D3E5, and its disks through a table of
;  jumps at $DE00. After FLEX is loaded, LOADFLEX writes both, and a few bytes of 6809 code that they
;  point to. Each of those is a call to this ROM and an RTS: so the 6809's side of the packages is
;  nothing but those calls, and all the work is done here.
;
;  A drive is 32,768 of the card's sectors, from sector 327,680 + 32,768 x the drive. It holds a FLEX
;  disk image as it came: FLEX's sectors of 256 bytes one after another, track 0's sectors first, so two of
;  FLEX's sectors are one of the card's. FLEX's sector s of track t is the image's sector t x n + s - 1,
;  where n is how many sectors the disk has on a track. The disk says that itself, in byte $27 of its
;  System Information Record (track 0, sector 3), and SPT keeps it for each drive.
; ============================================================

; ---- the calls, as FLEX's packages make them
        LOOSE
INCHE:  CALL KEYIN              ; 3: wait for a character, put it in A, and send it back
        STA AA
INCHE1: LDA LSR
        AND #$20
        JZ  INCHE1
        LDA AA
        STA RBR
        NEXT 2
        LOOSE
DOK:    STC BB,#0               ; 6: nothing to do, and no error. B = 0, Z on, C off
        STC ZF,#0
        STC CF,#0
        NEXT 2
        LOOSE
DERR:   STA BB                  ; an error: B = what went wrong, Z off, C on
        STA ZF
        STC CF,#$FF
        NEXT 2
        LOOSE
DFAIL:  LDA #$80                ; the card failed: "not ready"
        JMP DERR

; ---- 4: READ. FLEX's sector B of track A into the 256 bytes at X
        LOOSE
DREAD:  CALL DSECTOR
        JNZ DERR
DREAD1: PLANT EH,EL             ; a byte from SDBUF to the 6809's memory
        LDA HP
        LML TL,#0
        LMH A
        LDA M+
        ATPLANT EL
        STA M+
        INC EL
        JNZ DREAD2
        INC EH
DREAD2: INC TL
        JNZ DREAD1
        CALL SIRNOTE
        JMP DOK

; ---- 5: WRITE. The 256 bytes at X to FLEX's sector B of track A. The card's sector is written at once
        LOOSE
DWRITE: CALL DSECTOR
        JNZ DERR
DWRITE1:
        PLANT HP,TL             ; a byte from the 6809's memory to SDBUF
        LDA EL+
        LMPA
        ATPLANT TL
        STA M+
        INC EL
        JNZ DWRITE2
        INC EH
DWRITE2:
        INC TL
        JNZ DWRITE1
        STC BH,#>SDBUF
        CALL SDWR
        CALL SIRNOTE
        JMP DOK

; ---- READ's and WRITE's start: FLEX's sector B of track A in SDBUF, EL and EH = X, and TL = 0.
;      A = 0, or the error
        LOOSE
DSECTOR:
        STC R_FAIL,#>DFAIL,#<DFAIL
        LDA AA
        STA TRK
        LDA BB
        STA SEC
        CALL FIND
        STA T2
        LDA XL
        STA EL
        LDA XH
        STA EH
        STC TL,#0
        LDA T2
        RET DSECTOR

; ---- After FLEX's sector 3 of track 0 has gone by, which is the disk's System Information Record:
;      what it says of the sectors on a track is the drive's from now on
        LOOSE
SIRNOTE:
        LDA TRK
        JNZ SIRN9
        LDA SEC
        XOR #3
        JNZ SIRN9
        CALL SPTSIR
SIRN9:  RET SIRNOTE

; ---- The System Information Record is the FLEX sector in SDBUF: what its byte $27 says, the sectors on a
;      track, is the drive's. A = that
        LOOSE
SPTSIR: CALL SPTCELL
        LDA HP
        LML #$27
        LMH A
        LDA M+
        LML T1
        STA M+
        RET SPTSIR

; ---- T1 = the cell in SPT for the drive DRV
        LOOSE
SPTCELL:
        LDA DRV
        ADD #SPT
        STA T1
        RET SPTCELL

; ---- 7: DRIVE, and RESTORE: the drive that byte 3 of the file control block at X names is the one from
;      now on. 9: CHKRDY and QUICK: is it there? (It is not chosen.) A drive is there if its disk says how
;      many sectors it has on a track: 0, or no card, is no disk
        LOOSE
DREADY: LDA DRV
        STA ODRV
        CALL DRIVEX
        LDA ODRV
        STA DRV
        LDA T2
        JNZ DERR
        JMP DOK
        LOOSE
DDRIVE: CALL DRIVEX
        LDA T2
        JNZ DERR
        JMP DOK

;      T2 = 0 if the drive is there, or the error. DRV = the drive
        LOOSE
DRIVEX: STC R_FAIL,#>DRVX8,#<DRVX8
        LDA #3                  ; EL, EH = X + 3
        ADD XL
        STA EL
        LDA XH
        ADC #0
        STA EH
        LDA EL+
        LMPA
        STA T2
        SUB #4
        JNC DRVX7               ; drive 4 and up: none
        LDA T2
        STA DRV
        CALL GETSPT
        JZ  DRVX8
        STC T2,#0
        RET DRIVEX
        LOOSE
DRVX7:  STC T2,#$0F             ; "no such drive"
        RET DRIVEX
        LOOSE
DRVX8:  STC T2,#$80             ; "not ready"
        RET DRIVEX

; ---- 8: WARM. FLEX calls it after every command: what is known of the disks is forgotten, for the disk
;      in a drive may be another one now
        LOOSE
DWARM:  STC CURV,#0
        STC SPT,#0,#0
        STC SPT+2,#0,#0
        JMP DOK

; ---- SBUG's table at $F800 to $F81F, in RAM. Programs made for SWTPC's 6809 computers call their monitor,
;      SBUG, through ten addresses at $F800 to $F813, with JSR [$F80A] and the like, and go back to it at
;      $F814, START. Here each does the same job through FLEX and this ROM's own calls, and what cannot be
;      done here goes back to FLEX's warm start. It is written when FLEX starts. A program may use those bytes, and
;      the table is gone until FLEX starts again
        LOOSE
SBUGT:  AT  $F800
        BYTES $F8,$14,$F8,$14   ; $F800 MONITR and $F802 NEXTCM: START, below
        BYTES $D3,$70,$D3,$73   ; $F804 INCH: a key, not sent back. $F806 INCHE: a key, sent back
SBUGT1:
        BYTES $D3,$79,$D3,$76   ; $F808 INCHEK: Z off if a key has come. $F80A OUTCH: send A
        BYTES $F8,$19,$CD,$24   ; $F80C PDATA: below. $F80E PCRLF: FLEX's
SBUGT2:
        BYTES $CD,$1E,$F8,$14   ; $F810 PSTRNG: FLEX's. $F812 LRA, a memory map's real address: there is no map, so START
SBUGT3:
        BYTES $7E,$CD,$03       ; $F814 START: JMP $CD03, FLEX's warm start
        BYTES $01,$00           ; $F817 PRINT: this ROM's call 0, send A
        BYTES $A6,$80,$81,$04   ; $F819 PDATA: LDA ,X+  CMPA #4 (the text at X, up to a 4)
SBUGT4:
        BYTES $26,$F8,$39       ; $F81D BNE PRINT  RTS
        RET SBUGT

; ---- A = how many sectors the disk in drive DRV has on a track, from its System Information Record
;      if it is not known yet. Z is on if it has none: no disk
        LOOSE
GETSPT: CALL SPTCELL
        LML T1
        LDA M+
        JNZ GETSPT9
        STC IXL,#2,#0           ; the image's sector 2 is track 0's sector 3
        CALL CARDAT
        CALL GETSEC
        CALL SPTSIR
GETSPT9:
        RET GETSPT

; ---- Make FLEX's sector SEC of track TRK on drive DRV the one in SDBUF, and HP its page there.
;      A = 0, or $10, "not found", if the disk has no such sector
        LOOSE
FIND:   LDA SEC
        JZ  FIND8               ; a track's sectors count from 1
        LDA TRK
        JZ  FIND0               ; on track 0 how long a track is does not matter
        CALL GETSPT
        JZ  FIND8
        STA TS
        SUB SEC
        JC  FIND8               ; the track is not that long
        STC IXL,#0,#0
        LDA TRK
        STA CNT
FIND1:  LDA TS                  ; IX = TRK x the sectors on a track
        ADDS IXL
        JNC FIND1A
        INC IXH
FIND1A: DEC CNT
        JNZ FIND1
        JMP FIND2
        LOOSE
FIND0:  STC IXL,#0,#0
FIND2:  LDA SEC                 ; + SEC - 1
        SUB #1
        ADDS IXL
        JNC FIND3
        INC IXH
FIND3:  CALL CARDAT
        CALL GETSEC
        LDA #0
        RET FIND
        LOOSE
FIND8:  LDA #$10
        RET FIND

; ---- The image's sector IXL, IXH of drive DRV: C1 to C4 are the card's sector, and HP the page in SDBUF.
;      The card's sector is 327,680 + 32,768 x DRV + IX / 2, which is $50000 + DRV x $8000 + IX / 2
        LOOSE
CARDAT: STC C1,#0
        LDA DRV
        AND #2
        SHR A                   ; (the carry comes in at the top: AND takes it away again)
        AND #1
        ADD #5
        STA C2
        LDA DRV
        SHR A                   ; the carry = the drive's lowest bit,
        LDA IXH
        SHR A                   ;   and it goes in at the top. Each SHR's bit out goes into the next
        STA C3
        LDA IXL
        SHR A
        STA C4
        LDA #0
        ADC #>SDBUF             ; and the last one out is the half
        STA HP
        RET CARDAT

; ---- Make the card's sector C2 C3 C4 the one in SDBUF
        LOOSE
GETSEC: LDA CURV
        JZ  GETSEC1
        LDA C2
        XOR LS2
        JNZ GETSEC1
        LDA C3
        XOR LS3
        JNZ GETSEC1
        LDA C4
        XOR LS4
        JZ  GETSEC4             ; it is there already
GETSEC1:
        STC CURV,#0             ; LS2 to LS4 keep the sector's number, for SDINIT uses C1 to C4 for its own
        LDA C2
        STA LS2
        LDA C3
        STA LS3
        LDA C4
        STA LS4
        LDA R_FAIL              ; the caller's R_FAIL is kept, for GETSEC has its own while it tries
        STA GFAIL
        LDA R_FAIL+1
        STA GFAIL+1
        STC GTRY,#2
GETSEC2:
        STC R_FAIL,#>GETSECF,#<GETSECF
        LDA SDUP                ; a card that has failed, or is just put in, is started first
        JNZ GETSEC3
        CALL SDINIT
        STC SDUP,#1
GETSEC3:
        STC C1,#0
        LDA LS2
        STA C2
        LDA LS3
        STA C3
        LDA LS4
        STA C4
        STC BH,#>SDBUF
        CALL SDRD
        STC CURV,#1
        LDA GFAIL
        STA R_FAIL
        LDA GFAIL+1
        STA R_FAIL+1
GETSEC4:
        RET GETSEC
        LOOSE                   ; the card failed (SDERR has cleared SDUP and CURV): start it again and try
GETSECF:                        ;   once more. A card that was taken out and put back in works again so,
        DEC GTRY                ;   and one that is still out goes where the caller said
        JNZ GETSEC2
        LDA GFAIL
        STA R_FAIL
        LDA GFAIL+1
        STA R_FAIL+1
        RET FAIL

; ============================================================
;  Starting FLEX. A real 6809 FLEX machine reads its disk's boot sector, whose 6809 code loads FLEX.SYS.
;  The boot sector is for that machine's own disk controller, so this ROM does its work itself: bytes 5
;  and 6 of track 0's sector 1 are where FLEX.SYS begins (FLEX's LINK puts them there), and the file is
;  loaded as a FLEX program is: records of $02, an address, a count and so many bytes; $16 and an
;  address to start at. Then the two packages are written over whatever the file brought, so that a
;  FLEX of the general kind starts from any disk.
; ============================================================

        MACRO DRVCALL           ; one entry of the disks' table: a call to this ROM, \1, and RTS
        STI #$01
        STI #\1
        STI #$39
        ENDM
        MACRO LINK2             ; MAR = byte \1 of the FLEX sector in SDBUF
        LDA HP
        LML #\1
        LMH A
        ENDM
        LOOSE
LOADFLEX:
        STC R_FAIL,#>NOCARD,#<NOCARD
        STC SDUP,#0             ; (so the card is started)
        LDA SDFLD               ; After power-on or reset, "how this works" comes first, if the card has the text
        JZ  LOADFX1
        CALL SDINIT
        LDA #1
        STA SDUP
        CALL STPAGE
LOADFX1:
        STC DRV,#0
        STC CURV,#0
        STC SPT,#0,#0
        STC SPT+2,#0,#0
        STC TRK,#0,#1           ; TRK and SEC: the boot sector
        CALL FIND
        JNZ NOFLEX
        LINK2 5
        LDA M+
        STA TRK                 ; (STA moves MAR to the cell: so MAR is set again)
        LINK2 6
        LDA M+
        STA SEC
        OR  TRK
        JZ  NOFLEX              ; no FLEX.SYS has been linked
        STC XFRL,#<$CD00,#>$CD00        ; where FLEX starts, if the file does not say
        CALL FIND
        JNZ NOFLEX
        STC LP,#4               ; a sector's data comes after four bytes: where the next one is, and its number
LF1:    CALL GETB
        XOR #$02
        JZ  LF3                 ; $02: a record
        XOR #$14                ; ($02 then $14 is $16)
        JNZ LF1                 ; (anything else is nothing: the end of a sector is filled with 0)
        CALL GETB               ; $16: where to start
        STA XFRH
        CALL GETB
        STA XFRL
        JMP LF1
        LOOSE
LF3:    CALL GETB               ; the address,
        STA EH
        CALL GETB
        STA EL
        CALL GETB               ;   the count,
        STA LCNT
        JZ  LF1
LF4:    CALL GETB               ;   and the bytes. (GETB may read the card, which plants
        STA T2                  ;   addresses of its own: so the byte comes first)
        LDA EH                  ; ($FA00 to $FEFF is this ROM's: nothing goes there)
        SUB #$FA
        JC  LF5
        SUB #5
        JNC LF5
        JMP LF6
        LOOSE
LF5:    PLANT EH,EL
        LDA T2
        ATPLANT EL
        STA M+
LF6:    INC EL
        JNZ LF7
        INC EH
LF7:    DEC LCNT
        JNZ LF4
        JMP LF1

;      The file has ended: the packages, and FLEX goes. (A row of STI is never parted by the assembler, and the
;      ROM's free bytes are in short runs: so the labels LFP1, LFP2 ... are there only to part the rows)
        LOOSE
LFEND:  AT  $D370               ; the 6809's code that the packages point to: calls to this ROM
        STI #$01                ; $D370 INCHNE: a character, not sent back
        STI #$01
        STI #$39
        STI #$01                ; $D373 INCH: a character, and sent back
        STI #$03
        STI #$39
LFP1:
        STI #$01                ; $D376 OUTCH
        STI #$00
        STI #$39
        STI #$01                ; $D379 STAT
        STI #$02
        STI #$39
LFP2:
        STI #$39                ; $D37C an RTS: TINIT, and the timer's three, for there is no timer
        STI #$3B                ; $D37D an RTI: the handler of an interrupt that never comes
        AT  $D3E5               ; the terminal's table of addresses
        STI #$D3                ; INCHNE
        STI #$70
        STI #$D3                ; IHNDLR
        STI #$7D
        STI #$FF                ; SWIVEC: where FLEX puts its handler of SWI3, which is the 6809's own vector
        STI #$F2
LFP3:
        STI #$FF                ; IRQVEC: the same for IRQ
        STI #$F8
        STI #$D3                ; TMOFF
        STI #$7C
        STI #$D3                ; TMON
        STI #$7C
LFP4:
        STI #$D3                ; TMINT
        STI #$7C
        STI #$CD                ; MONITR: there is no monitor, so FLEX's warm start
        STI #$03
        STI #$D3                ; TINIT
        STI #$7C
LFP5:
        STI #$D3                ; STAT
        STI #$79
        STI #$D3                ; OUTCH
        STI #$76
        STI #$D3                ; INCH
        STI #$73
        AT  $DE00               ; the disks' table of jumps. Here each is a call and an RTS, three bytes too
        DRVCALL 4               ; READ
        DRVCALL 5               ; WRITE
LFP6:
        DRVCALL 6               ; VERIFY: it was written
        DRVCALL 7               ; RESTORE: as DRIVE
LFP7:
        DRVCALL 7               ; DRIVE
        DRVCALL 9               ; CHKRDY
LFP8:
        DRVCALL 9               ; QUICK
        DRVCALL 6               ; INIT
LFP9:
        DRVCALL 8               ; WARM
        DRVCALL 6               ; SEEK: there is nothing to seek
        CALL SBUGT              ; SBUG's table
        CALL FPATCH             ; the calls 10 and 11, if this is the FLEX they were made for
        STC SL,#<$C07F,#>$C07F  ; FLEX's stack, and FLEX goes
        LDA XFRL
        STA PCL
        LDA XFRH
        STA PCH
        JMP GO

; ---- FPATCH: the calls 10 and 11 put into FLEX, if FLEX's code is that of FLEX 9.1 as tools/flexdisk.py puts
;      it on a disk (FLEX.COR). FLEX.SYS on the disk is not changed: only the copy in memory. The code that the
;      calls stand in for is checked first, by the sum of its bytes: the loader, $D1A4-$D1FE, the FMS's way in,
;      $D47B-$D4CD, the putting and reading of a byte, $D57E-$D60C, and the writing of one, $D6D0-$D73E. Another FLEX, or one that a program has changed there,
;      is left as it is, and runs as fast as its own code
        LOOSE
FPATCH: STC TH,#0,#0
        STC EL,#$A4,#$D1
        STC CNT,#91
        CALL FSUM
        STC EL,#$7B,#$D4
        STC CNT,#83
        CALL FSUM
        STC EL,#$7E,#$D5
        STC CNT,#143
        CALL FSUM
        STC EL,#$D0,#$D6
        STC CNT,#111
        CALL FSUM
        LDA TL
        XOR #$41                ; the sum of the four is $A441
        JNZ FPATCH1
        LDA TH
        XOR #$A4
        JNZ FPATCH1
        LML #$D4,#$D1           ; BSR $D1E3 in the loader's loop: the call 10
        STI #$01
        STI #$0A
        LML #$7B,#$D4           ; TST $CCFC at the FMS's way in: the call 11
        STI #$01
        STI #$0B
FPATCH1:
        RET FPATCH
; ---- TH and TL + the CNT bytes from the address in EL and EH
        LOOSE
FSUM:   LDA EL+
        LMPA
        ADDS TL
        JNC FSUM1
        INC TH
FSUM1:  INC EL
        JNZ FSUM2
        INC EH
FSUM2:  DEC CNT
        JNZ FSUM
        RET FSUM

; ---- The next byte of the file that LOADFLEX loads. At the end of a sector, the next is the one
;      that its first two bytes name, or the end of the file if they are 0
        LOOSE
GETB:   LDA LP
        JNZ GETB1
        LINK2 0
        LDA M+
        STA TRK                 ; (STA moves MAR to the cell: so MAR is set again)
        LINK2 1
        LDA M+
        STA SEC
        OR  TRK
        JZ  LFEND               ; the end of the file
        CALL FIND
        JNZ NOFLEX
        STC LP,#4
GETB1:  LDA HP
        LML LP,#0
        LMH A
        LDA M+
        STA TB
        INC LP                  ; (which leaves LP in A)
        LDA TB
        RET GETB

; ---- The page at the start, with its text, FLEX.TXT
        MACRO STNAME
        AT  SDNAME
        TEXT "FLEX.TXT\0"
        ENDM
        MACRO STREAD
        STC BH,#>SDBUF
        CALL SDRD
        ENDM
        INCLUDE ../../shared/start-disk.asm

; ---- No card, or no FLEX on drive 0: say so, wait for a key, and try again
        LOOSE
NOCARD: AT  SDBUF
        TEXT "Card?\r\n\0"
        JMP NOFLEX1
        LOOSE
NOFLEX: AT  SDBUF
        TEXT "No FLEX"
NOFLEX2:                        ; (only to part the row: see LFEND)
        TEXT " on drive 0\r\n\0"
NOFLEX1:
        CALL SAY
        CALL KEYIN
        JMP LOADFLEX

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
        STC SDPN,#C0+176-256    ; (80 before C0, as a byte)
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
        STC SDUP,#0
        RET FAIL

; ============================================================
;  After a reset
; ============================================================

        LOOSE
COLD:   LDA #$83                ; 115,200 baud, 8 bits, no parity
        STA LCR
        STA FCR                 ; FIFOs on, and flow control at 8 characters
        LDA #4                  ; (7,372,800 Hz / 16 / 4 = 115,200)
        STA RBR
        LDA #0
        STA DLM
        LDA #3
        STA LCR                 ; (and now it is not 0: see NEG <, the code $00)
        LDA #$22                ; flow control on: with 8 characters waiting, the UART tells
        STA MCR                 ;   the terminal to stop
        STC SDFLD,#$18,#0       ; LOADFLEX is to show the line "how this works"
AGAIN1:
        INCLUDE ../../shared/clean.asm  ; a clean screen
        CALL T10SET             ; the table of the codes after $10
        STC DPR,#0              ; a 6809's reset: DP 0, and I and F on
        STC EFI,#$50
        STC HF,#0
        STC VF,#0,#0            ; V and C
        STC NF,#0,#1            ; N and Z
        JMP LOADFLEX            ; and FLEX is loaded from the card, and started
