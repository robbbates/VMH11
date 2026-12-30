; ============================================================
;  A TRIAL, not a ROM bank: the PDP-8's memory instructions and a few others in VMH11's own code, so that their
;  steps can be counted in tools/model.c and not on paper. notes/pdp8-study.md says what it is for, and trial.py
;  beside this file runs a small PDP-8 program on it and holds every register and word against pdp8.c's answer.
;
;  THE IDEA. A word of 12 bits is kept in two bytes, SHIFTED UP BY ONE:
;
;        high byte   0 0 0 w11 w10 w9 w8 w7          low byte   w6 w5 w4 w3 w2 w1 w0 0
;
;     1. AS AN INSTRUCTION its high byte is the operation (3 bits), I, and "this page": 32 kinds, and DISP
;        jumps by five bits. So one DISP finds the operation and the way of addressing, in one of 32 pages.
;     2. ITS LOW BYTE is the operand's place in the page, doubled: the byte's address as it stands. A page of
;        the PDP-8 is 128 words, 256 bytes: one page of the RAM.
;     3. AS A POINTER the high byte is a page of its field and the low byte the place in it. "LDA M+, LMP"
;        follows a pointer in field 0. Field f begins at page $20 * f.
;     4. AS A NUMBER it adds as two bytes do, and what falls out of its top is bit 5 of the high byte. L is
;        kept there, above AC: TAD's carry turns it over by itself. The bits above it are never looked at.
;
;  What it leaves out: interrupts, CIF's wait for a jump (EV is looked at, but nothing sets it), a page's end
;  at a field's end, most of the OPRs, every IOT but CDF.
; ============================================================

ACL     = $00           ; AC, low byte: bit 0 is always 0
ACH     = $01           ; bits 0 to 4: AC's high ones. Bit 5: L. Above: nothing
TL      = $02
TH      = $03
EV      = $04           ; not 0: something is to be looked at when the program jumps (a CIF, or interrupts on)
EL      = $08           ; the low byte of an operand's address
IFB     = $09           ; the first page of the instructions' field. EL and IFB are a pointer to page 0
PL      = $0A           ; a pointer's low byte,
PH      = $0B           ;   and its page in RAM
PCL     = $0C           ; the PDP-8's PC: on the instruction that is being done
PCH     = $0D
CL      = $0E           ; the low byte of an operand's address in this page: CL and CPH are a pointer
CPH     = $0F           ; PCH once more
DFB     = $10           ; the first page of the data field
LCR     = $FB

SCR     = $FD00         ; where a store plants the page that it goes to
TOPR    = $FC00         ; by an OPR's low byte: where its code is

; ---- The next instruction. 13 steps
        MACRO NEXT
        LDA #2
        ADDS PCL
        LMP
        LDA M+
        DISP JNC
        JMP NEXTC
        ENDM

; ---- The next but one: a skip
        MACRO SKIP
        LDA #4
        ADDS PCL
        LMP
        LDA M+
        DISP JNC
        JMP NEXTC
        ENDM

; ---- AC + the word. \1 is the pair that points to it: EL for page 0, CL for this page. MAR is there already
        MACRO TADD
        LDA M+
        ADDS ACL
        LDA \1+
        LMP
        INM
        LDA M+
        ADCS ACH
        NEXT
        ENDM

        MACRO ANDD
        LDA M+
        AND ACL
        STA ACL
        LDA \1+
        LMP
        INM
        LDA M+
        OR  #$E0                ; L stays
        AND ACH
        STA ACH
        NEXT
        ENDM

; ---- MAR at the word that the pointer at MAR points to, in the data field. PL and PH keep the way there
        MACRO FOLLOW
        LDA M+
        STA PL                  ; (MAR is on PH, so the page has to be fetched anew)
        LDA \1+
        LMP
        INM
        LDA M+
        ADD DFB
        STA PH
        LDA PL+
        LMP
        ENDM

; ---- AC to the word whose page is in A and whose low byte is in \1. Then AC is 0
        MACRO DCAD
        LML \1,#>SCR
        STA M+
        STA M+
        LDA ACL
        LML \1,#>SCR
        LMH M+
        STA M+
        LDA ACH
        AND #$1F
        LML \1,#>SCR
        INM
        LMH M+
        STA M+
        STC ACL,#0
        LDA #$20
        AND ACH
        STA ACH
        NEXT
        ENDM

; ---- The word at MAR + 1, and the next instruction skipped if it is 0 then. \1 is the pair that points to it,
;      \2 is a label for the rare ways: a carry, and with a Z behind it 0
        MACRO ISZD
        LDA #2
        ADDS M+
        JC  \2
        NEXT
        LOOSE
\2:     INC M+                  ; the high byte + 1
        AND #$1F
        JZ  \2Z
        NEXT
        LOOSE
\2Z:    LDA \1+                  ; it was 7777: the high byte is $20 now, and has to be 0
        LMP
        INM
        STI #0
        SKIP
        ENDM

; ---- Is it one of the eight words that count by themselves? A = the low byte
        MACRO AUTO
        AND #$F0
        XOR #$10
        JZ  \1
        ENDM

; ==== the 32 places ====
        PLACE $00               ; AND z. A reset comes here too
        STA EL
        LDA LCR
        JZ  COLD
        LDA EL+
        LMP
        ANDD EL

        LOOSE
COLD:   LDA #3
        STA LCR
        LDA PCL+
        LMP
        LDA M+
        DISP

        LOOSE
NEXTC:  INC PCH
        STA CPH
        LDA PCL+
        LMP
        LDA M+
        DISP

        PLACE $01               ; AND c
        STA CL+
        LMP
        ANDD CL
        PLACE $04               ; TAD z
        STA EL+
        LMP
        TADD EL
        PLACE $05               ; TAD c
        STA CL+
        LMP
        TADD CL
        PLACE $06               ; TAD I z
        STA EL
        AUTO TADA
        LDA EL+
        LMP
TAD6:   FOLLOW EL
        TADD PL
        LOOSE
TADA:   LDA EL+
        LMP
        LDA #2                  ; the pointer + 1 first
        ADDS M+
        JC  STOP                ; (into the next page: left out of the trial)
TADA2:  LDA EL+
        LMP
        JMP TAD6
        PLACE $07               ; TAD I c
        STA CL+
        LMP
        FOLLOW CL
        TADD PL
        PLACE $08               ; ISZ z
        STA EL+
        LMP
        ISZD EL,ISZEC
        PLACE $09               ; ISZ c
        STA CL+
        LMP
        ISZD CL,ISZCC
        PLACE $0C               ; DCA z
        STA EL
        LDA IFB
        DCAD EL
        PLACE $0D               ; DCA c
        STA EL
        LDA PCH
        DCAD EL
        PLACE $0E               ; DCA I z
        STA EL
        AUTO STOP
        LDA EL+
        LMP
        FOLLOW EL
        LDA PH
        DCAD PL
        PLACE $0F               ; DCA I c
        STA CL+
        LMP
        FOLLOW CL
        LDA PH
        DCAD PL

        PLACE $11               ; JMS c: PC + 1 goes to the word, and PC to the one after it
        STA EL
        LDA EV
        JNZ STOP
        LDA PCH
        LML EL,#>SCR
        STA M+
        STA M+
        LDA #2
        ADD PCL
        LML EL,#>SCR
        LMH M+
        STA M+                  ; (a carry here, at the page's last word, is left out of the trial)
        LDA PCH
        SUB IFB
        LML EL,#>SCR
        INM
        LMH M+
        STA M+
        LDA EL
        STA PCL
        NEXT
        PLACE $13               ; JMS I c
        STA CL
        LDA EV
        JNZ STOP
        LDA CL+
        LMP
        LDA M+
        STA PL
        LDA CL+
        LMP
        INM
        LDA M+
        ADD IFB
        STA PH
        LML PL,#>SCR
        STA M+
        STA M+
        LDA #2
        ADD PCL
        LML PL,#>SCR
        LMH M+
        STA M+
        LDA PCH
        SUB IFB
        LML PL,#>SCR
        INM
        LMH M+
        STA M+
        LDA PH
        STA PCH
        STA CPH
        LDA PL
        STA PCL
        NEXT
        PLACE $15               ; JMP c
        STA PCL
        LDA EV
        JNZ STOP
        LDA PCL+
        LMP
        LDA M+
        DISP
        PLACE $17               ; JMP I c
        STA CL
        LDA EV
        JNZ STOP
        LDA CL+
        LMP
        LDA M+
        STA PCL
        LDA CL+
        LMP
        INM
        LDA M+
        ADD IFB
        STA PCH
        STA CPH
        LDA PCL+
        LMP
        LDA M+
        DISP

        PLACE $19               ; IOT 62xx: CDF alone, in the trial. The low byte is 1 f f f 0 1 0 of 62f1, doubled
        STA TL
        AND #$70                ; f in bits 4 to 6: a field is $20 pages, so it goes up by one
        ADD A
        STA DFB
        NEXT

        PLACE $1C               ; OPR, group 1
        LML A,#>TOPR
        DISP
        PLACE $1D               ; the same with CLA: only 7300, CLA CLL, and 7200 in the trial
        STC ACL,#0
        AND #$80
        JNZ CLACLL
        LDA #$20
        AND ACH
        STA ACH
        NEXT
        LOOSE
CLACLL: STC ACH,#0
        NEXT
        PLACE $22               ; 7041, CIA: AC = -AC (its place in the table is this one)
        LDA #0
        SUB ACL
        STA TL
        LDA ACH
        XOR #$1F                ; the high bits turned over, and + 1 if the low ones were 0
        STA ACH
        LDA TL
        STA ACL
        JZ  CIAC
        NEXT
        LOOSE
CIAC:   INC ACH
        NEXT
        PLACE $62               ; 7004, RAL. L is bit 5 of ACH
        LDA ACH
        AND #$20
        SUB #1                  ; no borrow means L was on
        LDA ACL
        JC  RAL0
        ADDS ACL
        LDA ACH
        ADCS ACH
        LDA #2
        ADDS ACL
        NEXT
        LOOSE
RAL0:   ADDS ACL
        LDA ACH
        ADCS ACH
        NEXT
        PLACE $1E               ; OPR, group 2 without CLA: 7440 SZA, 7450 SNA, 7500 SMA, 7510 SPA, 7402 HLT
        LML A,#>TOPR
        INM
        DISP
        PLACE $23               ; SZA
        LDA ACL
        JNZ SZA1
        LDA ACH
        AND #$1F
        JNZ SZA1
        SKIP
        LOOSE
SZA1:   NEXT
        PLACE $43               ; SPA
        LDA ACH
        AND #$10
        JNZ SPA1
        SKIP
        LOOSE
SPA1:   NEXT
        PLACE $63               ; HLT
STOP:   LDA ACL
        LDA ACH
        LDA PCL
        LDA PCH
        LDA DFB
STOP2:  JMP STOP2
