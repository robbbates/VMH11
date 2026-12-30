; ============================================================
;  EDIT: a text editor for the whole screen, for a ROM bank of its own.
;  It opens a file from the SD card, shows it on a terminal of 80 by 24, and saves it. For
;  programs of all the languages here, and just as good for a letter. docs/editor.md has the keys.
;
;  THE TEXT, AND THE GAP. The text is in RAM. If it lay there in one piece, each letter typed
;  in the middle would have to push all that follows one place up: 50,000 bytes for one key.
;  So it lies in two pieces, with all the free room between them, and that gap is always
;  where the cursor is:
;
;       BUF                 GS                     GE                  END
;       | text before the cursor |  the gap: free  | text after the cursor |
;
;  - To type a letter: store it at GS, and GS moves up by one. Nothing else moves.
;  - Backspace: GS moves down by one. Delete: GE moves up by one. The letter is in the gap now,
;    and so it is gone.
;  - To move the cursor right: carry the letter at GE over to GS, and both move up. A jump
;    carries all that lies between. That is the price, and it is small: 37 steps for a letter.
;
;  So an address below GS, or from GE up, is a place in the text, and one between is none. A
;  pointer that walks along the text has to hop: when it comes to GS, it goes on at GE.
;
;  A byte 10 (LF) ends a line, and mostly there is a 13 (CR) before it. One LF stands just
;  below BUF and one at END. They are no part of the text: they are there so that a loop
;  that looks for the end of a line always finds one.
;
;  THE SCREEN. RAM has a copy of what the terminal shows, SCR. To draw is to work out each row
;  as it should be, hold it against the copy, and send what is different. So nobody has to
;  think about what a key changes on the screen, drawing can stop at any row when a key
;  comes, and the next time puts right whatever is still wrong.
;
;  RESET. RAM keeps the text when RESET is pressed. Page HDR says where it is, and if it is
;  saved. Two sums over the text show whether it is still ours: see COMMIT and RECOVER.
;
;  In this ROM P, Q, W, GS and GE are 16-bit numbers in two cells, low half first.
; ============================================================

; ---- page $FE: cells. The first 16 are the registers: 0 to 7 for values, 8 to 15 for pointers
CH      = $00           ; a character
SDT     = $01           ; the card: a byte on its way somewhere,
LASTQ   = $01           ;   (or, while the text is moved, and so the card is not at work, where Q has to stop)
SDS     = $02           ;   the byte going out and coming in,
SDB     = $03           ;   and the count of its bits
COL     = $04           ; a column, 0 to 79
ROW     = $05           ; a row, 0 to 23
FIRST   = $05           ;   (or, for FIND, the first letter of what is looked for)
WL      = $06           ; W: a place in the text that a routine is given
WH      = $07
PL      = $08           ; P: walks along the text
PH      = $09
QL      = $0A           ; Q: the other pointer
QH      = $0B
GSL     = $0C           ; where the gap starts
GSH     = $0D
GEL     = $0E           ; where it ends: the letter that the cursor is on
GEH     = $0F
; ---- the rest are plain cells
T       = $10
CNT     = $11
S1L     = $12           ; the sum of the text's bytes,
S1H     = $13
S2L     = $14           ;   and the sum of its bytes XOR $55
S2H     = $15
LNL     = $16           ; the number of the cursor's line
LNH     = $17
TOPL    = $18           ; the first letter on the screen
TOPH    = $19
RL      = $1A           ; where a row starts: see ROWOF
RH      = $1B
GOAL    = $1C           ; the column that Up and Down keep to
GOALK   = $1D           ; not 0: the last key was Up or Down, and GOAL holds
CHAIN   = $1E           ; not 0: the last key was Ctrl-X or Ctrl-C, and the next line joins it
CLNL    = $1F           ; how many bytes are cut or copied
CLNH    = $20
; what LAY says of the row that it laid out
LEN     = $21           ; how many columns it fills
WRAPF   = $22           ; the line goes on in the next row
ENDT    = $23           ; the text ends in this row
CURC    = $24           ; the column of the cursor, or $FF if it is not in this row
; the last change, for Ctrl-Z
UPL     = $25           ; where it starts
UPH     = $26
UEL     = $27           ; where what was put in ends
UEH     = $28
UDL     = $29           ; how many bytes were taken out
UDH     = $2A
UTL     = $2B           ; how many were put in and taken out, together
UTH     = $2C
USL     = $2D           ; where in UBUF the first of those taken out is
USH     = $2E
UNEW    = $2F           ; not 0: whatever comes next is a new change
; the terminal
TR      = $30           ; the row and column where its cursor is. $FF: nobody knows
TC      = $31
ATT     = $32           ; 1: it is writing dark on light
CROW    = $33           ; where the cursor should be when all is drawn
CCOL    = $34
DRAWN   = $35           ; the screen is right
DPL     = $36           ; drawing: where this row starts,
DPH     = $37
NPL     = $38           ;   and the next one
NPH     = $39
NEND    = $3A           ;   (there is no next one)
OLDLEN  = $3B
TXC     = $3C           ; the byte that TX sends
; the bracket that belongs to the one at the cursor
MATL    = $3D           ; where it is. 0: there is none
MATH    = $3E
MLL     = $3F           ; the number of its line
MLH     = $40
OPEN    = $41           ; the kind at the cursor, and the other one of the pair
SHUT    = $42
DEPTH   = $43
; keys
RIN     = $44           ; RING: where the next key goes in,
ROUT    = $45           ;   and where the next comes out
PREVK   = $46
KN      = $47
TMR     = $48           ; (two)
MSGL    = $4A           ; what the bottom line says until the next key. Page 0: nothing
MSGH    = $4B
; the line that is typed at the bottom
FLDN    = $4C           ; how long it is
FLDMAX  = $4D
FRESH   = $4E           ; the first letter typed takes the place of all of it
ASKL    = $4F           ; the question
ASKH    = $50
NEEDN   = $51           ; how long the text to find is
LAST    = $52           ; finding: this is the last place
; numbers
N0      = $53
N1      = $54
N2      = $55
REM     = $56
CNTL    = $57
DP      = $58           ; the digits' stack
; the card. sd.asm wants these
C0      = $60           ; C0 to C5: the card's command
C1      = $61
C2      = $62
C3      = $63
C4      = $64
C5      = $65
SDPRE   = C0-40
SDSEL   = $66
SDTO    = $67           ; (two)
SDIDLE  = $69
SDN     = $6A           ; (two)
SDW     = $6C
SDNB    = $6D
SDQ     = $6E
SDJ     = $6F
SLOT    = $70
DOFF    = $71
DSEC    = $72
SDP     = $73
; files
FREE    = $74           ; the entry that the file is going to have
NOLD    = $75           ; how many entries have its name already
NAMED   = $76           ; the name was typed just now
WDONE   = $77           ; the text's end has been written
LOADING = $78           ; the old text is gone, and the new one is not all here
; the list of files
LISTM   = $79           ; the list is on the screen, not the text
NF      = $7A           ; how many files there are
LK      = $7B           ; the one that is chosen: 0 is "new text"
LTOP    = $7C           ; the first one on this screen
LJ      = $7D
LC      = $7E           ; the column where its name goes
LSEC    = $7F           ; the sector of the directory that is in SDBUF
DEST    = $80           ; the last column of a stretch that DIFF looks at, and one more
STEP    = $BF           ; MOVETO: how many bytes go at once
SPL     = $81           ; where a line ends
SPH     = $82
UIL     = $83           ; Ctrl-Z: how many bytes had been put in
UIH     = $84
IXL     = $85           ;   and a place in UBUF
IXH     = $86
I       = $87
MAP     = $88           ; 24 cells: which row of SCR each row of the screen is in. To $9F
WRL     = $A0           ; LAY: the place after a CR
WRH     = $A1
T2      = $A2
T3      = $A3
LEFTL   = $A4           ; Ctrl-Z: how many are still to do
LEFTH   = $A5
BIG0    = $A6           ; how long the file is that is to be opened: three bytes
BIG1    = $A7
BIG2    = $A8
DIGITS  = $A9           ; the digits of a number, up from here. To $B0
FOLDER  = $B1           ; the folder of the card that the list shows, or that a file is saved in
FI      = $B2           ; places in FOLDT, and in a name: see folder-of.asm
FE      = $B3
FP      = $B4
FQ      = $B5
        RETURNS $C0,$EF

; ---- the UART
RBR     = $F8
DLM     = $F9
FCR     = $FA
LCR     = $FB
MCR     = $FC
LSR     = $FD
MSR     = $FE

; ---- memory
RING    = 0             ; a page: keys that have come and are not looked at yet
ROWBUF  = 1             ; a page: a row of the screen, as it should be. 80 bytes
FLD     = $0160         ; the line that is typed at the bottom. 64 bytes
NEEDLE  = $01A0         ; the text to find. 64 bytes
PARK    = 2             ; a page where PUT leaves the high half of a pointer
INDEX   = 3             ; a page: the entries of the files in the list. Or, when a file is saved,
                        ;   those that have its name already
TXT     = $0400         ; what this ROM says
SDBUF   = $0800         ; a sector of the card, and its two bytes of checksum
SDNAME  = $0B00         ; the name of a file, with a 0 as its 13th byte
FOLDT   = $0B20         ; the folders' names
SCR     = $0C00         ; what the terminal shows. Two rows in a page, 128 bytes apart: 80 characters,
SLEN    = 80            ;   and then how many columns are filled
CLIP    = $1800         ; what was cut or copied. 4K
UBUF    = $2800         ; what the last change took out. 4K, and it goes round
BUF     = $3801         ; the text, up to
END     = $FDFF         ;   here
MOST    = END-BUF-510   ;   (50,176 bytes. M_BIG2 says it too)
HDR     = $FF           ; a page: what a RESET must not lose
WHICH   = $08           ;   which of the two places below holds, 0 or 8
SLOT0   = $10           ;   GS, GE and the two sums,
SLOT1   = $18           ;   twice
NAME    = $20           ;   the file's name, and a 0
MODF    = $2D           ;   1: the text is not saved
FOLDH   = $2E           ;   the file's folder

ROWS    = 23            ; rows of text. The 24th says what is going on
WIDE    = 79            ; columns of text. The 80th is for the mark of a line that goes on
MARK    = 28            ;   which is a dark \ on light
FILES   = 105           ; so many files are on a screen of the list
TENTHS  = 256           ; (a loop that ends at 0, n times round, starts at 256-n)

; ---- keys, as KEY gives them. Those that a terminal sends as a row of bytes get the code of a
;      Ctrl key that does nothing else here
LEFTK   = 28
RIGHTK  = 29
UPK     = 30
DOWNK   = 31
HOMEK   = 23            ; Ctrl-W
ENDK    = 5             ; Ctrl-E
PGUPK   = 21            ; Ctrl-U
PGDNK   = 4             ; Ctrl-D
DELK    = 7             ; Ctrl-G

        INCLUDE ../../shared/folders.asm

; ---- macros
        MACRO GET               ; A = the byte that a pointer points at: GET P's low half
        LDA \1+
        LMP
        LDA M+
        ENDM
        MACRO PUT               ; store a cell where a pointer points: PUT P's low half,cell
        LDA \1+1                ;   A cannot hold the page and the byte at once. So the page is first
        LML \1,#PARK            ;   left in page PARK, where LMH M+ can fetch it
        STA M+
        LDA \2
        LML \1,#PARK
        LMH M+
        STA M+
        ENDM
        MACRO COPY              ; one 16-bit number becomes another: COPY to,from
        LDA \2
        STA \1
        LDA \2+1
        STA \1+1
        ENDM
        MACRO LESS              ; and becomes less by a number: LESS P's low half,#1
        LDA \1
        SUB \2
        STA \1
        LDA \1+1
        SBB #0
        STA \1+1
        ENDM
        MACRO MORE              ; or more
        LDA \1
        ADD \2
        STA \1
        LDA \1+1
        ADC #0
        STA \1+1
        ENDM
        MACRO SAY               ; the bottom line says this until the next key
        LDM MSGL
        STI #<\1
        STI #>\1
        ENDM

; ============================================================
;  Power on, and RESET
; ============================================================
        LDA #$83                ; UART: 115,200 baud, 8 bits, no parity, FIFOs, and flow control
        STA LCR
        STA FCR
        LDA #4
        STA RBR
        LDA #0
        STA DLM
        LDA #$03
        STA LCR
        LDA #$22
        STA MCR
        LDM RIN
        STI #0
        STI #0                  ; (ROUT)
        LDM PREVK
        STI #0
        LDM MSGL
        STI #0
        STI #0
        LDM NEEDN
        STI #0
        LDM CLNL
        STI #0
        STI #0
        LDM GOALK
        STI #0
        STI #0                  ; (CHAIN)
        LDM LOADING
        STI #0
        STI #0                  ; (LISTM)
        LDM UDL                 ; no change to take back
        STI #0
        STI #0
        STI #0                  ; (UT)
        STI #0
        STI #0                  ; (US)
        STI #0
        STI #1                  ; (UNEW)
        LML #<BUF-1,#>BUF-1     ; the two LFs that are no part of the text
        STI #10
        LML #<END,#>END
        STI #10
        LDM TOPL
        STI #<BUF
        STI #>BUF
        FOLDERS
        LDM FOLDER
        STI #F_TXT
        AT   TXT
M_NONAME = HERE
        TEXT "(no name)\0"
M_UNSAVED = HERE
        TEXT "not saved\0"
M_ISSAVED = HERE
        TEXT "saved\0"
M_LINE  = HERE
        TEXT "Line \0"
M_COL   = HERE
        TEXT "Col \0"
M_KEYS  = HERE
        TEXT "^S save ^O open ^F find ^Z undo\0"
M_KEPT  = HERE
        TEXT "From before the RESET: not saved!\0"
M_SAVED = HERE
        TEXT "Saved\0"
M_FULL  = HERE
        TEXT "The text is full\0"
M_NOUNDO = HERE
        TEXT "Nothing to take back\0"
M_NOCLIP = HERE
        TEXT "Nothing cut or copied yet\0"
M_CLIP  = HERE
        TEXT "Too much: it holds 4096 letters\0"
M_NOTF  = HERE
        TEXT "Not found\0"
M_ROUND = HERE
        TEXT "Found, from the top again\0"
M_ONLY  = HERE
        TEXT "This is the only one\0"
M_ISIN  = HERE
        TEXT "Its \0"
M_ISIN2 = HERE
        TEXT " is in line \0"
M_NC    = HERE
        TEXT "No card\0"
M_OLD   = HERE
        TEXT "Card too old\0"
M_FAIL  = HERE
        TEXT "Card error\0"
M_FAILS = HERE
        TEXT "Card error: NOT saved\0"
M_NOT   = HERE
        TEXT "The card is not formatted\0"
M_CFULL = HERE
        TEXT "Folder full: 255 files. NOT saved\0"
M_NOF   = HERE
        TEXT "That file is gone\0"
M_BIG   = HERE
        TEXT "Too big: \0"
M_BIG2  = HERE
        TEXT ". Room: 50176\0"
A_FIND  = HERE
        TEXT "Esc: back.  Find: \0"
A_NAME  = HERE
        TEXT "Esc: back.  Save as: \0"
A_DROP  = HERE
        TEXT "This text is not saved. Open another, and lose it? (Y or N)\0"
A_OVER  = HERE
        TEXT "There is a file of that name. Write over it? (Y or N)\0"
A_RISK  = HERE
        TEXT "Folder full: write over the old file? Pulled out now, it is lost. (Y or N)\0"
A_SAVING = HERE
        TEXT "Saving\0"
A_READ  = HERE
        TEXT "Reading the card\0"
A_LIST  = HERE
        TEXT "Arrows: choose  Enter: open  Tab: another folder  Esc: back to the text\0"
L_TITLE = HERE
        TEXT "VMH11 EDITOR. The files in folder \0"
L_NEW   = HERE
        TEXT "(new text)\0"
        CALL CLS

; ---- Is there a text of ours in RAM that was not saved? RAM is full of junk when the power comes
;      on, and after a RESET another ROM may have written there. So everything has to be right:
;      our mark, a place for the gap that can be, and both sums over all of the text
RECOVER:
        LML #0,#HDR
        LDA M+
        XOR #'V'
        JNZ FRESHT
        LDA M+
        XOR #'M'
        JNZ FRESHT
        LDA M+
        XOR #'H'
        JNZ FRESHT
        LDA M+
        XOR #'E'
        JNZ FRESHT
        LDA M+
        XOR #'D'
        JNZ FRESHT
        LDA M+
        XOR #'I'
        JNZ FRESHT
        LDA M+
        XOR #'T'
        JNZ FRESHT
        LDA M+
        XOR #'1'
        JNZ FRESHT
        LDA M+                  ; WHICH: 0 or 8
        ADD #SLOT0
        STA I
        AND #$F7
        XOR #SLOT0
        JNZ FRESHT
        LML #MODF,#HDR
        LDA M+
        XOR #1
        JNZ FRESHT              ; it was saved: nothing is lost
        MACRO KEPT              ; a cell = the next byte of page HDR
        LML I,#HDR
        LDA M+
        STA \1
        INC I
        ENDM
        KEPT GSL
        KEPT GSH
        KEPT GEL
        KEPT GEH
        KEPT WL                 ; (the sums, for later)
        KEPT WH
        KEPT N0
        KEPT N1
        LDA GSL                 ; BUF or above?
        SUB #<BUF
        LDA GSH
        SBB #>BUF
        JC  FRESHT
        LDA GEL                 ; at least 256 bytes of gap?
        SUB GSL
        LDA GEH
        SBB GSH
        JC  FRESHT
        JZ  FRESHT
        LDA #<END               ; END or below?
        SUB GEL
        LDA #>END
        SBB GEH
        JC  FRESHT
        CALL SUMUP
        LDA S1L
        XOR WL
        JNZ FRESHT
        LDA S1H
        XOR WH
        JNZ FRESHT
        LDA S2L
        XOR N0
        JNZ FRESHT
        LDA S2H
        XOR N1
        JNZ FRESHT
        LML #NAME+12,#HDR       ; (a name always ends)
        STI #0
        CALL COMMIT
        SAY M_KEPT
        JMP MAIN
FRESHT: CALL NEWTEXT
        JMP LIST

; ---- an empty text with no name
NEWTEXT:
        LML #MODF,#HDR
        STI #0
        LML #NAME,#HDR
        STI #0
        LDA FOLDER              ; it belongs to the folder that the list shows
        LML #FOLDH,#HDR
        STA M+
        LDM GSL
        STI #<BUF
        STI #>BUF
        STI #<END               ; (GE)
        STI #>END
        CALL SUMUP
        CALL COMMIT
        LML #0,#HDR
        TEXT "VMHEDIT1"
        CALL TEXTNEW
        RET NEWTEXT
; ---- what every new text starts with
TEXTNEW:
        LDM TOPL
        STI #<BUF
        STI #>BUF
        LDM UTL
        STI #0
        STI #0
        LDM UNEW
        STI #1
        RET TEXTNEW

; ============================================================
;  The keys, and what each one does
; ============================================================
MAIN:   LDA GOALK               ; GOALK and CHAIN are set to 2 by the keys that they are about. So at
        JZ  MAIN1               ;   the next key they are 1, and at the one after that 0
        DEC GOALK
MAIN1:  LDA CHAIN
        JZ  MAIN2
        DEC CHAIN
MAIN2:  LDM DRAWN
        STI #0
MAIN3:  CALL KEYQ               ; keys first. The screen is drawn when there are none
        JNZ MAIN4
        LDA DRAWN
        JNZ IDLE
        CALL DRAW
        JMP MAIN3
IDLE:   JMP MAIN3
MAIN4:  CALL KEY
        JZ  MAIN3               ; (nothing: a key that the terminal has and this has not, or the LF of a CR LF)
        LDM MSGH                ; what was said has been read
        STI #0
        LDM MATL                ; and the bracket that DRAW found is only true until the text changes: the keys
        STI #0                  ;   below lay out rows too
        STI #0
        LDA CH
        SUB #32
        JC  CTRLS
        LDA CH
        XOR #127
        JZ  BACK
; ---- a letter goes in at the cursor
LETTER: CALL ROOM
        CALL UCHECK
        CALL UPUTIN
        CALL PUTIN
        JMP MAIN
; ---- a control key
CTRLS:  LDA CH
        XOR #13
        JZ  ENTER
        LDA CH
        XOR #9
        JZ  LETTER
        LDA CH
        XOR #8
        JZ  BACK
        LDA CH
        XOR #UPK
        JZ  UP
        LDA CH
        XOR #DOWNK
        JZ  DOWN
        LDA CH
        XOR #LEFTK
        JZ  LEFT
        LDA CH
        XOR #RIGHTK
        JZ  RIGHT
        LDA CH
        XOR #DELK
        JZ  DELETE
        LDA CH
        XOR #HOMEK
        JZ  HOME
        LDA CH
        XOR #ENDK
        JZ  TOEND
        LDA CH
        XOR #PGUPK
        JZ  PAGEUP
        LDA CH
        XOR #PGDNK
        JZ  PAGEDN
        LDA CH
        XOR #24                 ; Ctrl-X
        JZ  CUT
        LDA CH
        XOR #3                  ; Ctrl-C
        JZ  COPYL
        LDA CH
        XOR #22                 ; Ctrl-V
        JZ  PASTE
        LDA CH
        XOR #26                 ; Ctrl-Z
        JZ  UNDO
        LDA CH
        XOR #6                  ; Ctrl-F
        JZ  FIND
        LDA CH
        XOR #19                 ; Ctrl-S
        JZ  SAVE
        LDA CH
        XOR #1                  ; Ctrl-A
        JZ  SAVEAS
        LDA CH
        XOR #15                 ; Ctrl-O
        JZ  OPENF
        LDA CH
        XOR #20                 ; Ctrl-T
        JZ  TOTOP
        LDA CH
        XOR #2                  ; Ctrl-B
        JZ  TOBOT
        LDA CH
        XOR #12                 ; Ctrl-L: draw it all anew
        JNZ MAIN                ; (the others do nothing)
        CALL CLS
        JMP MAIN

; ---- Enter. The new line ends as the line above it does: CR LF, or LF alone if that is what the
;      file has. It is a change of its own for Ctrl-Z
ENTER:  CALL ROOM
        LDM UNEW
        STI #1
        CALL LINEEND
        JZ  ENTER1
        LDM CH
        STI #13
        CALL UCHECK
        CALL UPUTIN
        CALL PUTIN
ENTER1: LDM CH
        STI #10
        CALL UCHECK
        CALL UPUTIN
        CALL PUTIN
        LDM UNEW
        STI #1
        JMP MAIN
; ---- does a line end here have a CR? A = 0: no. The line above says so, or in the first line its own
;      end. With neither it has
LINEEND:
        COPY WL,GSL
        CALL LSTART             ; P = where the cursor's line starts
        LDA PL
        XOR #<BUF
        JNZ LINEE1
        LDA PH
        XOR #>BUF
        JZ  LINEE2
LINEE1: LESS PL,#2              ; the byte before the LF of the line above
        GET PL
        XOR #13
        JZ  LINEE4
LINEE3: LDA #0
        JMP LINEE5
LINEE2: CALL LFWARD             ; P = the LF of this line
        LDA PH
        XOR #>END
        JNZ LINEE6
        LDA PL
        XOR #<END
        JZ  LINEE4              ; there is none
LINEE6: LDA PL                  ; (if the cursor is on the LF, there is no CR)
        XOR GEL
        JNZ LINEE1A
        LDA PH
        XOR GEH
        JZ  LINEE3
LINEE1A:
        LESS PL,#1
        GET PL
        XOR #13
        JNZ LINEE3
LINEE4: LDA #1
LINEE5: RET LINEEND

; ---- Is there room for one more? If not, this does not come back.
;      The gap never closes below 256 bytes, because MOVETO needs somewhere to put a page of text
;      before it takes the old one away. (A key wants two at the most: this keeps 510)
ROOM:   LDA GEL
        SUB GSL
        LDA GEH
        SBB GSH
        SUB #2
        JC  FULL
        RET ROOM
FULL:   SAY M_FULL
        JMP MAIN

; ---- Backspace, and Delete. A CR LF goes as one
BACK:   CALL LEFTN
        JZ  MAIN
BACK1:  CALL UCHECK
        CALL TAKEB
        CALL UTAKEB
        DEC CNT
        JNZ BACK1
        CALL SNAP
        JMP MAIN
DELETE: CALL RIGHTN
        JZ  MAIN
DEL1:   CALL UCHECK
        CALL TAKEF
        CALL UTAKEF
        DEC CNT
        JNZ DEL1
        CALL SNAP
        JMP MAIN
; ---- Something was taken out from between a CR and a LF, and now they are the end of a line. The
;      cursor cannot stand between those two: it goes before both
SNAP:   GET GEL
        XOR #10
        JNZ SNAP9
        LDA GEL                 ; (the LF at END is not one of the text's)
        XOR #<END
        JNZ SNAP1
        LDA GEH
        XOR #>END
        JZ  SNAP9
SNAP1:  COPY WL,GSL
        LESS WL,#1
        COPY PL,WL
        GET PL
        XOR #13
        JNZ SNAP9
        CALL MOVETO
SNAP9:  RET SNAP

; ---- the arrows
LEFT:   CALL LEFTN
        JZ  MAIN
        COPY WL,GSL
        LESS WL,CNT
        CALL MOVETO
        JMP MAIN
RIGHT:  CALL RIGHTN
        JZ  MAIN
        COPY WL,GEL
        MORE WL,CNT
        CALL MOVETO
        JMP MAIN
UP:     CALL SETGOAL
        CALL UP1
        JMP MAIN
DOWN:   CALL SETGOAL
        CALL DOWN1
        JMP MAIN
; ---- a screen up or down: the text on the screen moves with the cursor
PAGEUP: CALL SETGOAL
        LDM I
        STI #ROWS-1
PGU1:   LDA GSL                 ; (TOP can be below the cursor, if the screen was not drawn since)
        SUB TOPL
        LDA GSH
        SBB TOPH
        JC  PGU2
        LDA TOPL
        XOR #<BUF
        JNZ PGU1A
        LDA TOPH
        XOR #>BUF
        JZ  PGU2
PGU1A:  COPY WL,TOPL
        LESS WL,#1
        CALL ROWOF
        COPY TOPL,RL
PGU2:   CALL UP1
        JZ  MAIN
        DEC I
        JNZ PGU1
        JMP MAIN
PAGEDN: CALL SETGOAL
        LDM I
        STI #ROWS-1
PGD1:   CALL DOWN1
        JZ  MAIN
        COPY PL,TOPL
        LDA GSL
        SUB PL
        LDA GSH
        SBB PH
        JC  PGD2
        CALL LAY
        LDA GSL                 ; (only if that is not past the cursor)
        SUB PL
        LDA GSH
        SBB PH
        JC  PGD2
        COPY TOPL,PL
PGD2:   DEC I
        JNZ PGD1
        JMP MAIN
; ---- Home and End: of the line, and not only of its row
HOME:   COPY WL,GSL
        CALL LSTART
        COPY WL,PL
        CALL MOVETO
        JMP MAIN
TOEND:  CALL LFWARD
        LDA PL
        XOR GEL
        JNZ TOEND1
        LDA PH
        XOR GEH
        JZ  MAIN                ; the cursor is there
TOEND1: COPY WL,PL
        LDA PL
        XOR #<END
        JNZ TOEND2
        LDA PH
        XOR #>END
        JZ  TOEND3
TOEND2: LESS PL,#1              ; is there a CR before the LF?
        GET PL
        XOR #13
        JNZ TOEND3
        COPY WL,PL
TOEND3: CALL MOVETO
        JMP MAIN
TOTOP:  LDM WL
        STI #<BUF
        STI #>BUF
        CALL MOVETO
        JMP MAIN
TOBOT:  LDM WL
        STI #<END
        STI #>END
        CALL MOVETO
        JMP MAIN

; ============================================================
;  The text. These five are all that ever change it
; ============================================================
; ---- put the byte in CH in at the cursor
PUTIN:  PUT GSL,CH
        INC GSL
        JNZ PUTIN1
        INC GSH
PUTIN1: LDA CH
        XOR #10
        JNZ PUTIN2
        INC LNL
        JNZ PUTIN2
        INC LNH
PUTIN2: LDA CH
        ADDS S1L
        LDA #0
        ADCS S1H
        LDA CH
        XOR #$55
        ADDS S2L
        LDA #0
        ADCS S2H
        LML #MODF,#HDR
        STI #1
        CALL COMMIT
        RET PUTIN
; ---- take out the byte before the cursor. CH = that byte
TAKEB:  LESS GSL,#1
        GET GSL
        STA CH
        XOR #10
        JNZ TAKEB1
        LESS LNL,#1
TAKEB1: CALL TAKEN
        RET TAKEB
; ---- take out the byte that the cursor is on
TAKEF:  GET GEL
        STA CH
        INC GEL
        JNZ TAKEF1
        INC GEH
TAKEF1: CALL TAKEN
        RET TAKEF
; ---- and take it off the sums
TAKEN:  LESS S1L,CH
        LDA CH
        XOR #$55
        STA T
        LESS S2L,T
        LML #MODF,#HDR
        STI #1
        CALL COMMIT
        RET TAKEN

; ---- Move the cursor to W, which is a place in the text: GS or below, or GE or above. The text
;      between goes to the other side of the gap. It goes in pieces of up to 64 bytes, and after
;      each one COMMIT writes down how far it is. If RESET comes in the middle of a piece, that
;      piece is still in its old place, for the gap is never less than 256 bytes: so it is no harm.
;
;      A piece is copied from P to Q, upwards, whichever way the cursor goes. All of Q's side is in
;      one page. So the page is left in PARK first, for all 64, and then a byte can go from M+ to
;      M+ in A, without being put down on the way: 30 steps for each
MOVETO: LDA WL                  ; T = how far it is still, or 64 if it is more
        SUB GSL
        STA T
        LDA WH
        SBB GSH
        JC  MOVEDN
        OR  T
        JZ  MOVE9               ; W is GS: it is there
        LDA WL
        SUB GEL
        STA T
        LDA WH
        SBB GEH
        JZ  MOVEU1
        LDM T
        STI #64
MOVEU1: LDA T
        JZ  MOVE9               ; W is GE: that is the same place
        LDA GSL                 ; up: from GE to GS. STEP = how many until GS is a multiple of 64
        AND #63
        XOR #63
        ADD #1
        CALL SMALLER
        COPY PL,GEL
        COPY QL,GSL
        MORE GEL,STEP
        MORE GSL,STEP
        CALL MOVE
        LDA CNT
        ADDS LNL
        LDA #0
        ADCS LNH
        JMP MOVE8
MOVEDN: LDA GSL                 ; down: from below GS to below GE
        SUB WL
        STA T
        LDA GSH
        SBB WH
        JZ  MOVED1
        LDM T
        STI #64
MOVED1: LDA GEL                 ; STEP = how many until GE is a multiple of 64
        SUB #1
        AND #63
        ADD #1
        CALL SMALLER
        LESS GSL,STEP
        LESS GEL,STEP
        COPY PL,GSL
        COPY QL,GEL
        CALL MOVE
        LESS LNL,CNT
MOVE8:  CALL COMMIT
        CALL POLL
        JMP MOVETO
MOVE9:  RET MOVETO
; ---- STEP = A or T, whichever is smaller
SMALLER:
        STA STEP
        LDA T
        SUB STEP
        JNC SMALL1
        LDA T
        STA STEP
SMALL1: RET SMALLER
; ---- copy STEP bytes from P to Q. CNT = how many of them were LF
MOVE:   LDM CNT
        STI #0
        LDA QL
        ADD STEP
        STA LASTQ
        LDA QL                  ; the page, into PARK
        AND #$C0
        STA T
        LDA QH
        LML T,#PARK
        MACRO EIGHT
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        STA M+
        ENDM
        EIGHT
        EIGHT
        EIGHT
        EIGHT
        EIGHT
        EIGHT
        EIGHT
        EIGHT
MOVEB:  LDA PL+
        LMP
        LDA M+                  ; the byte
        LML QL,#PARK
        LMH M+                  ; (MAR = Q)
        STA M+
        XOR #10
        JZ  MOVELF
MOVEB1: INC PL
        JZ  MOVEPH
MOVEB2: INC QL
        XOR LASTQ
        JNZ MOVEB
        RET MOVE
MOVELF: INC CNT
        JMP MOVEB1
MOVEPH: INC PH
        JMP MOVEB2

; ---- Write down where the text is now, for RECOVER. RESET can come between any two steps. So
;      there are two places for these eight bytes, and WHICH says which one holds. The other
;      one is filled, and then WHICH changes, by one store: before it the old text holds, and
;      after it the new one, and both are whole
        MACRO KEEP              ; \1: where in page HDR, \2: a cell
        LDA \2
        LML #\1,#HDR
        STA M+
        ENDM
COMMIT: LML #WHICH,#HDR
        LDA M+
        JNZ COMM0
        KEEP SLOT1,GSL
        KEEP SLOT1+1,GSH
        KEEP SLOT1+2,GEL
        KEEP SLOT1+3,GEH
        KEEP SLOT1+4,S1L
        KEEP SLOT1+5,S1H
        KEEP SLOT1+6,S2L
        KEEP SLOT1+7,S2H
        LML #WHICH,#HDR
        STI #8
        JMP COMM9
COMM0:  KEEP SLOT0,GSL
        KEEP SLOT0+1,GSH
        KEEP SLOT0+2,GEL
        KEEP SLOT0+3,GEH
        KEEP SLOT0+4,S1L
        KEEP SLOT0+5,S1H
        KEEP SLOT0+6,S2L
        KEEP SLOT0+7,S2H
        LML #WHICH,#HDR
        STI #0
COMM9:  RET COMMIT

; ---- the two sums over the whole text, and the number of the cursor's line
SUMUP:  LDM S1L
        STI #0
        STI #0
        STI #0                  ; (S2)
        STI #0
        STI #1                  ; (LN)
        STI #0
        LDM CNT
        STI #1                  ; (1 while P is before the cursor: lines are counted)
        LDM PL
        STI #<BUF
        STI #>BUF
SUMUP1: LDA PL
        XOR GSL
        JNZ SUMUP2
        LDA PH
        XOR GSH
        JNZ SUMUP2
        COPY PL,GEL             ; hop over the gap
        LDM CNT
        STI #0
SUMUP2: LDA PH
        XOR #>END
        JNZ SUMUP3
        LDA PL
        XOR #<END
        JZ  SUMUP9
SUMUP3: GET PL
        STA CH
        ADDS S1L
        LDA #0
        ADCS S1H
        LDA CH
        XOR #$55
        ADDS S2L
        LDA #0
        ADCS S2H
        LDA CH
        XOR #10
        JNZ SUMUP4
        LDA CNT
        JZ  SUMUP4
        INC LNL
        JNZ SUMUP4
        INC LNH
SUMUP4: INC PL
        AND #63                 ; (keys come every 640 steps, and the UART holds 16. Every loop here looks for
        JNZ SUMUP1              ;   them in good time. Here it is after each 64 bytes)
        CALL POLL
        LDA PL
        JNZ SUMUP1
        INC PH
        JMP SUMUP1
SUMUP9: RET SUMUP

; ============================================================
;  Finding the way about in the text
; ============================================================
; ---- CNT = how many bytes the cursor moves by to the left, and A too: 2 for a CR LF, 0 at the start
LEFTN:  LDM CNT
        STI #0
        LDA GSL
        XOR #<BUF
        JNZ LEFTN1
        LDA GSH
        XOR #>BUF
        JZ  LEFTN9
LEFTN1: INC CNT
        COPY PL,GSL
        LESS PL,#1
        GET PL
        XOR #10
        JNZ LEFTN9
        LESS PL,#1              ; (at the very start this is the LF below BUF, and no CR)
        GET PL
        XOR #13
        JNZ LEFTN9
        INC CNT
LEFTN9: LDA CNT
        RET LEFTN
; ---- and to the right
RIGHTN: LDM CNT
        STI #0
        LDA GEL
        XOR #<END
        JNZ RIGHT1
        LDA GEH
        XOR #>END
        JZ  RIGHT9
RIGHT1: INC CNT
        COPY PL,GEL
        GET PL
        XOR #13
        JNZ RIGHT9
        MORE PL,#1
        LDA PL                  ; (the LF at END is not the CR's)
        XOR #<END
        JNZ RIGHT2
        LDA PH
        XOR #>END
        JZ  RIGHT9
RIGHT2: GET PL
        XOR #10
        JNZ RIGHT9
        INC CNT
RIGHT9: LDA CNT
        RET RIGHTN

; ---- P = where the line starts that W is in. W is GS or below
LSTART: COPY PL,WL
LSTAR1: LDA PL
        AND #127
        JNZ LSTAR2
        CALL POLL
        LDA PL
        JNZ LSTAR2
        DEC PH
LSTAR2: DEC PL
        GET PL
        XOR #10
        JNZ LSTAR1
        MORE PL,#1
        RET LSTART
; ---- P = the LF that ends the cursor's line. At the end of the text that is the one at END
LFWARD: COPY PL,GEL
LFWAR1: GET PL
        XOR #10
        JZ  LFWAR9
        INC PL
        AND #127
        JNZ LFWAR1
        CALL POLL
        LDA PL
        JNZ LFWAR1
        INC PH
        JMP LFWAR1
LFWAR9: RET LFWARD

; ---- Lay out a row of the screen in ROWBUF, from P on. Afterwards P is where the next row starts.
;
;      A line that is too long for the screen goes on in the next row. The text is never changed for
;      that: only the screen shows it so. A row holds 79 columns, and is broken after its last
;      space, or, if it has none, where it is full. In the 80th column there is a mark then.
;      A tab goes to the next column that is a multiple of 8. Other control characters are shown
;      as a dark letter on light: 1 as A, 2 as B. Those from 127 to 159 are a dark ?.
;      In ROWBUF, and in SCR, a letter is itself, and one that is dark on light has a code that no
;      letter has: see SENDC
LAY:    CALL POLL
        LDM COL
        STI #0
        LDM WRAPF
        STI #0
        STI #0                  ; (ENDT)
        STI #$FF                ; (CURC)
LAY1:   LDA PL                  ; at the gap? Then the cursor is here, and the text goes on after it
        XOR GSL
        JZ  LAYGAP
LAY2:   LDA PL                  ; is this the bracket that belongs to the one at the cursor?
        XOR MATL
        JZ  LAYMAT
LAY3:   GET PL
        STA CH
LAY4:   SUB #32
        JC  LAYCTL
        SUB #95                 ; (127, less the 32)
        JC  LAYPUT
        SUB #33                 ; (160, less those)
        JC  LAYHI
LAYPUT: LDA COL
        XOR #WIDE
        JZ  LAYWRAP
        LDA CH
        LML COL,#ROWBUF
        STA M+
        INC COL
LAYON:  INC PL
        JNZ LAY1
        INC PH
        JMP LAY1
LAYGAP: LDA PH
        XOR GSH
        JNZ LAY2
        LDA COL
        STA CURC
        COPY PL,GEL
        JMP LAY2
LAYMAT: LDA PH
        XOR MATH
        JNZ LAY3
        GET PL                  ; ( ) are $28 and $29, [ ] $5B and $5D, { } $7B and $7D. SENDC says
        STA CH                  ;   which code stands for each when it is dark on light
        SUB #$30
        JC  LAYM1
        LDA CH
        AND #$20
        JZ  LAYM2
        LDA CH
        ADD #$20
        STA CH
        JMP LAYPUT
LAYM1:  LDA CH
        ADD #$60
        STA CH
        JMP LAYPUT
LAYM2:  LDA CH
        SUB #$40
        STA CH
        JMP LAYPUT
LAYHI:  LDM CH
        STI #127
        JMP LAYPUT
LAYCTL: LDA CH
        XOR #10
        JZ  LAYEND
        LDA CH
        XOR #13
        JZ  LAYCR
        LDA CH
        XOR #9
        JNZ LAYPUT
        LDA COL                 ; a tab
        XOR #WIDE
        JZ  LAYWRAP
LAYTAB: LML COL,#ROWBUF
        STI #' '
        INC COL
        XOR #WIDE
        JZ  LAYON
        LDA COL
        AND #7
        JNZ LAYTAB
        JMP LAYON
LAYCR:  COPY WRL,PL             ; a CR ends the line if a LF of the text's follows
        MORE WRL,#1
        LDA WRL
        XOR GSL
        JNZ LAYCR1
        LDA WRH
        XOR GSH
        JZ  LAYPUT
LAYCR1: LDA WRL
        XOR #<END
        JNZ LAYCR2
        LDA WRH
        XOR #>END
        JZ  LAYPUT
LAYCR2: LDA WRL
        LDM WRH
        LMP
        LDA M+
        XOR #10
        JNZ LAYPUT
        COPY PL,WRL
LAYEND: LDA PL                  ; the end of the line, or of the text
        XOR #<END
        JNZ LAYE1
        LDA PH
        XOR #>END
        JNZ LAYE1
        LDM ENDT
        STI #1
LAYE1:  MORE PL,#1
        LDA COL
        STA LEN
        JMP LAY9
; ---- the row is full, and the letter that P is at has no place in it. Go back to after the last space
LAYWRAP:
        INC WRAPF
        LDA COL                 ; (79)
LAYW1:  SUB #1
        JZ  LAYW2               ; none: it is broken here
        STA COL
        LML COL,#ROWBUF
        LDA M+
        XOR #' '
        JZ  LAYW3
        LDA COL
        JMP LAYW1
LAYW2:  LDM COL
        STI #WIDE-1
LAYW3:  INC COL                 ; COL = how many columns stay
        LDA #WIDE
        SUB COL
        STA CNT                 ; and so many letters go to the next row
        LDA CURC
        XOR #$FF
        JZ  LAYW4
        LDA CURC
        SUB COL
        JC  LAYW4
        LDM CURC                ; the cursor goes with them
        STI #$FF
LAYW4:  LDA PL                  ; P goes back by CNT. T = how far it is past GE
        SUB GEL
        STA T
        LDA PH
        SBB GEH
        JC  LAYW5               ; not past it at all
        JNZ LAYW5               ; far past it
        LDA CNT
        SUB T
        JC  LAYW5
        STA T                   ; T letters of them are before the gap. (Or none, and the next row
        COPY PL,GSL             ;   starts at the cursor: a place at the cursor is always called GS)
        LESS PL,T
        JMP LAYW6
LAYW5:  LESS PL,CNT
LAYW6:  LDA CNT                 ; and the row's end is blank
        JZ  LAYW8
        LML COL,#ROWBUF
LAYW7:  STI #' '
        SUB #1
        JNZ LAYW7
LAYW8:  LML #WIDE,#ROWBUF
        STI #MARK
        LDM LEN
        STI #80
LAY9:   RET LAY

; ---- R = where the row starts that W is in. W is GS or below. LAY has just laid out that row, so
;      P is the start of the next one, and CURC tells of the cursor
ROWOF:  CALL LSTART
ROWOF1: COPY RL,PL
        CALL LAY
        LDA WRAPF
        JZ  ROWOF9              ; the line's last row
        LDA WL
        SUB PL
        LDA WH
        SBB PH
        JNC ROWOF1
ROWOF9: RET ROWOF

; ---- Up and Down keep to the column where the first of them started
SETGOAL:
        LDA GOALK
        JNZ SETG1
        COPY WL,GSL
        CALL ROWOF
        LDA CURC
        STA GOAL
SETG1:  LDM GOALK
        STI #2
        RET SETGOAL
; ---- a row up, and a row down. A = 0 if there is none
UP1:    COPY WL,GSL
        CALL ROWOF
        LDA RL
        XOR #<BUF
        JNZ UP1A
        LDA RH
        XOR #>BUF
        JZ  UP1B
UP1A:   COPY WL,RL
        LESS WL,#1
        CALL ROWOF
        CALL TOGOAL
        LDA #1
UP1B:   RET UP1
DOWN1:  COPY WL,GSL
        CALL ROWOF
        LDA ENDT
        XOR #1
        JZ  DOWN1B
        COPY RL,PL
        CALL TOGOAL
        LDA #1
DOWN1B: RET DOWN1
; ---- put the cursor in the row that starts at R, in column GOAL or as near before it as there is
;      a letter
TOGOAL: COPY PL,RL
        CALL LAY
        LDA WRAPF               ; the last column in it: of a line that goes on, its last letter.
        XOR #1                  ;   Of one that ends, the place after it
        JNZ TOGO1
        LDA COL
        SUB #1
        STA COL
TOGO1:  LDA COL
        SUB GOAL
        JC  TOGO2
        LDA GOAL
        STA COL
TOGO2:  CALL POLL
        COPY PL,RL
        LDM CNT                 ; CNT = the column that P is in
        STI #0
TOGO3:  LDA PL
        XOR GSL
        JNZ TOGO4
        LDA PH
        XOR GSH
        JNZ TOGO4
        COPY PL,GEL
TOGO4:  LDA CNT
        XOR COL
        JZ  TOGO9
        GET PL
        XOR #9
        JNZ TOGO5
        LDA CNT                 ; a tab: to the next multiple of 8
        OR  #7
        STA CNT
TOGO5:  INC CNT
        XOR #WIDE+1             ; (a tab at the right edge stops there: 79 is no multiple of 8)
        JNZ TOGO6
        DEC CNT
TOGO6:  LDA CNT
        SUB #1                  ; is that past it? Then it stays before the tab
        SUB COL
        JNC TOGO9
        INC PL
        JNZ TOGO3
        INC PH
        JMP TOGO3
TOGO9:  COPY WL,PL
        CALL MOVETO
        RET TOGOAL

; ============================================================
;  Ctrl-Z. What the last change was, so that it can be taken back.
;
;  Any change is this: at one place in the text, some bytes were taken out and others put in.
;  Those that were put in are in the text, from UP to UE. Those that were taken out are kept in
;  UBUF, UD of them from US on. Typing on, or rubbing out further, at the same place makes the
;  same change bigger. So Ctrl-Z takes back all that was typed there, up to an Enter.
;
;  To take it back is to do the same thing the other way round. That is a change too, so
;  Ctrl-Z again brings it all back.
;
;  UBUF goes round: after its last byte comes its first. So bytes can be added at either end,
;  for Backspace takes them out in front of the others and Delete after them.
; ============================================================
; ---- before every byte: does it go on from the last change? If not, a new one starts
UCHECK: LDA UNEW
        JNZ UCHEC1
        LDA UEL
        XOR GSL
        JNZ UCHEC1
        LDA UEH
        XOR GSH
        JNZ UCHEC1
        LDA UTH                 ; (and one change is 4096 bytes at the most: as much as UBUF holds)
        XOR #>4096
        JNZ UCHEC2
UCHEC1: COPY UPL,GSL
        LDA GSL
        STA UEL
        LDA GSH
        STA UEH
        LDM UDL
        STI #0
        STI #0
        STI #0                  ; (UT)
        STI #0
        LDM UNEW
        STI #0
UCHEC2: RET UCHECK
; ---- a byte is put in
UPUTIN: INC UEL
        JNZ UPUTI1
        INC UEH
UPUTI1: INC UTL
        JNZ UPUTI2
        INC UTH
UPUTI2: RET UPUTIN
; ---- the byte in CH was taken out, before the cursor. If this change put it in, that is all there is to it
UTAKEB: LDA UEL
        XOR UPL
        JNZ UTAKB1
        LDA UEH
        XOR UPH
        JZ  UTAKB2
UTAKB1: LESS UEL,#1
        LESS UTL,#1
        JMP UTAKB9
UTAKB2: LESS UEL,#1
        LESS UPL,#1
        LESS USL,#1             ; it goes before those that are there
        COPY IXL,USL
        CALL UKEEP
UTAKB9: RET UTAKEB
; ---- the same after the cursor
UTAKEF: LDA USL                 ; it goes after them
        ADD UDL
        STA IXL
        LDA USH
        ADC UDH
        STA IXH
        CALL UKEEP
        RET UTAKEF
UKEEP:  CALL UPLACE
        PUT QL,CH
        INC UDL
        JNZ UKEEP1
        INC UDH
UKEEP1: INC UTL
        JNZ UKEEP2
        INC UTH
UKEEP2: RET UKEEP
; ---- Q = the place in UBUF that IX says. Only its last 12 bits count: that is how it goes round
UPLACE: LDA IXL
        STA QL
        LDA IXH
        AND #$0F
        ADD #>UBUF
        STA QH
        RET UPLACE

UNDO:   LDA UTL
        OR  UTH
        JNZ UNDO1
        SAY M_NOUNDO
        JMP MAIN
UNDO1:  COPY WL,UEL             ; go to UE. If it is past the cursor, all of the gap is between
        LDA GSL
        SUB UEL
        LDA GSH
        SBB UEH
        JNC UNDO2
        LDA GEL
        SUB GSL
        STA T
        LDA GEH
        SBB GSH
        STA CH
        LDA T
        ADDS WL
        LDA CH
        ADCS WH
UNDO2:  CALL MOVETO
        LDA UEL                 ; UI = how many were put in
        SUB UPL
        STA UIL
        LDA UEH
        SBB UPH
        STA UIH
        LDA USL                 ; they go into UBUF after the others, the last one first
        ADD UDL
        STA IXL
        LDA USH
        ADC UDH
        STA IXH
        LDA UIL
        ADDS IXL
        LDA UIH
        ADCS IXH
        COPY LEFTL,UIL
UNDO3:  LDA LEFTL
        OR  LEFTH
        JZ  UNDO4
        LESS LEFTL,#1
        LESS IXL,#1
        CALL TAKEB
        CALL UPLACE
        PUT QL,CH
        CALL POLL
        JMP UNDO3
UNDO4:  COPY IXL,USL            ; and those that were taken out go back in
        COPY LEFTL,UDL
UNDO5:  LDA LEFTL
        OR  LEFTH
        JZ  UNDO6
        LESS LEFTL,#1
        CALL UPLACE
        GET QL
        STA CH
        CALL PUTIN
        MORE IXL,#1
        CALL POLL
        JMP UNDO5
UNDO6:  COPY USL,IXL            ; IX is after them: there lie the ones that were put in
        COPY UDL,UIL
        COPY UEL,GSL
        LDM UNEW
        STI #1
        CALL SNAP
        JMP MAIN

; ============================================================
;  Ctrl-X, Ctrl-C and Ctrl-V: whole lines
; ============================================================
CUT:    LDM LAST                ; (LAST: 1 to cut, 0 to copy)
        STI #1
        JMP CUT1
COPYL:  LDM LAST
        STI #0
        LDA CHAIN               ; after the last line of the text there is no other to copy
        JZ  CUT1
        LDA GEL
        XOR #<END
        JNZ CUT1
        LDA GEH
        XOR #>END
        JZ  CUTNO
CUT1:   COPY WL,GSL             ; to the start of the line
        CALL LSTART
        COPY WL,PL
        CALL MOVETO
        CALL LFWARD             ; SP = its end: after the LF
        COPY SPL,PL
        LDA PL
        XOR #<END
        JNZ CUT2
        LDA PH
        XOR #>END
        JZ  CUT3
CUT2:   MORE SPL,#1
CUT3:   LDA SPL                 ; N = how long it is
        SUB GEL
        STA N0
        LDA SPH
        SBB GEH
        STA N1
        OR  N0
        JZ  CUTNO               ; nothing there
        LDA CHAIN
        JNZ CUT4
        LDM CLNL
        STI #0
        STI #0
CUT4:   LDA N0                  ; does it fit, with those that are there? (2 more, for a line end)
        ADD CLNL
        STA T
        LDA N1
        ADC CLNH
        JC  CUTBIG              ; (past 64K)
        STA CH
        LDA T
        ADD #1
        LDA CH
        ADC #0
        SUB #>4096
        JC  CUT5
CUTBIG: SAY M_CLIP
        JMP MAIN
CUTNO:  LDA CHAIN               ; what is held already stays, and the next line may still join it
        JZ  MAIN
        LDM CHAIN
        STI #2
        JMP MAIN
CUT5:   LDM CHAIN
        STI #2
        COPY PL,GEL
CUT6:   CALL POLL
        GET PL                  ; copy it
        CALL CLIPIN
        INC PL
        JNZ CUT7
        INC PH
CUT7:   LDA PL
        XOR SPL
        JNZ CUT6
        LDA PH
        XOR SPH
        JNZ CUT6
        LDA CH                  ; the text's last line may have no end. Here it gets one
        XOR #10
        JZ  CUT8
        CALL LINEEND
        JZ  CUT7A
        LDA #13
        CALL CLIPIN
CUT7A:  LDA #10
        CALL CLIPIN
CUT8:   LDA LAST
        JNZ CUT9
        COPY WL,SPL             ; copied: on to the next line
        CALL MOVETO
        JMP MAIN
CUT9:   CALL UCHECK             ; cut: take it out
        CALL TAKEF
        CALL UTAKEF
        CALL POLL
        LDA GEL
        XOR SPL
        JNZ CUT9
        LDA GEH
        XOR SPH
        JNZ CUT9
        JMP MAIN
; ---- the byte in A goes to the end of CLIP
CLIPIN: STA CH
        LDA CLNL
        STA QL
        LDA CLNH
        ADD #>CLIP
        STA QH
        PUT QL,CH
        INC CLNL
        JNZ CLIPI1
        INC CLNH
CLIPI1: RET CLIPIN
; ---- Ctrl-V: the lines go in above the cursor's
PASTE:  LDA CLNL
        OR  CLNH
        JNZ PASTE1
        SAY M_NOCLIP
        JMP MAIN
PASTE1: LDA GEL                 ; T and A = the gap, less what goes in
        SUB GSL
        STA T
        LDA GEH
        SBB GSH
        STA CH
        LDA T
        SUB CLNL
        LDA CH
        SBB CLNH
        JC  FULL
        SUB #2
        JC  FULL
        COPY WL,GSL
        CALL LSTART
        COPY WL,PL
        CALL MOVETO
        LDM UNEW
        STI #1
        LDM IXL
        STI #0
        STI #0
PASTE2: LDA IXL
        STA QL
        LDA IXH
        ADD #>CLIP
        STA QH
        GET QL
        STA CH
        CALL UCHECK
        CALL UPUTIN
        CALL PUTIN
        CALL POLL
        INC IXL
        JNZ PASTE3
        INC IXH
PASTE3: LDA IXL
        XOR CLNL
        JNZ PASTE2
        LDA IXH
        XOR CLNH
        JNZ PASTE2
        LDM UNEW
        STI #1
        JMP MAIN

; ============================================================
;  Ctrl-F: find. Capitals and small letters are the same to it
; ============================================================
FIND:   LDA NEEDN               ; the line starts with what was looked for last
        STA FLDN
        LDM QL
        STI #0
FIND1:  LDA QL
        XOR NEEDN
        JZ  FIND2
        LDA QL
        ADD #<NEEDLE
        LML A,#>NEEDLE
        LDA M+
        STA CH
        CALL FLDPUT
        INC QL
        JMP FIND1
FIND2:  LDM FLDMAX
        STI #40
        LDM ASKL
        STI #<A_FIND
        STI #>A_FIND
        CALL PROMPT
        JZ  MAIN
        LDA FLDN
        JZ  MAIN
        STA NEEDN
        LDM QL
        STI #0
FIND3:  CALL FLDGET
        LDA QL
        ADD #<NEEDLE
        STA T
        LDA CH
        LML T,#>NEEDLE
        STA M+
        INC QL
        XOR NEEDN
        JNZ FIND3
; ---- P goes from the letter after the cursor to the end, then from the top to the cursor, and
;      last of all it is at the cursor itself
        LDM LAST
        STI #0
        SAY 0
        LML #<NEEDLE,#>NEEDLE
        LDA M+
        STA FIRST
        COPY PL,GEL
        LDA GEL
        XOR #<END
        JNZ FIND7
        LDA GEH
        XOR #>END
        JNZ FIND7
FIND4:  LDA PL
        XOR #<END
        JNZ FIND5
        LDA PH
        XOR #>END
        JNZ FIND5
        SAY M_ROUND
        LDM PL
        STI #<BUF
        STI #>BUF
FIND5:  LDA PL
        XOR GSL
        JNZ FIND6
        LDA PH
        XOR GSH
        JNZ FIND6
        SAY M_ONLY
        INC LAST
        COPY PL,GEL
FIND6:  GET PL                  ; most letters are not the first one of NEEDLE: do not call SAME for those.
        XOR FIRST               ;   A capital and its small letter differ by $20
        AND #$DF
        JNZ FIND6A
        CALL SAME
        JZ  FOUND
FIND6A: LDA LAST
        JNZ NOTFND
FIND7:  INC PL
        AND #63
        JNZ FIND4
        CALL POLL
        LDA PL
        JNZ FIND4
        INC PH
        JMP FIND4
FOUND:  COPY WL,PL
        CALL MOVETO
        JMP MAIN
NOTFND: SAY M_NOTF
        JMP MAIN
; ---- is NEEDLE at P? A = 0: yes
SAME:   CALL POLL
        COPY QL,PL
        LDM CNT
        STI #0
SAME1:  LDA QL
        XOR GSL
        JNZ SAME2
        LDA QH
        XOR GSH
        JNZ SAME2
        COPY QL,GEL
SAME2:  LDA QL
        XOR #<END
        JNZ SAME3
        LDA QH
        XOR #>END
        JZ  SAME8
SAME3:  GET QL
        CALL UPPER
        STA T
        LDA CNT
        ADD #<NEEDLE
        LML A,#>NEEDLE
        LDA M+
        CALL UPPER
        XOR T
        JNZ SAME9
        INC QL
        JNZ SAME4
        INC QH
SAME4:  INC CNT
        XOR NEEDN
        JNZ SAME1
        JMP SAME9
SAME8:  LDA #1
SAME9:  RET SAME
; ---- a small letter in A becomes a capital
UPPER:  STA CH
        SUB #'a'
        JC  UPPER1
        SUB #26
        JNC UPPER1
        LDA CH
        SUB #32
        STA CH
UPPER1: LDA CH
        RET UPPER

; ============================================================
;  The bracket that belongs to the one at the cursor
; ============================================================
; ---- MAT = where it is, or page 0, and ML = the number of its line. It is about the bracket that the
;      cursor is on. If it is on none, about a closing one just before it, for that is the one
;      that was typed last
MATCH:  LDM MATL
        STI #0
        STI #0
        COPY MLL,LNL
        LDM DEPTH
        STI #1
        LDA GEL
        XOR #<END
        JNZ MATCH1
        LDA GEH
        XOR #>END
        JZ  MATCH2
MATCH1: COPY PL,GEL
        GET PL
        CALL BRACKET
        JZ  MATCH2
        XOR #1
        JZ  MATFW1
        COPY PL,GSL
        JMP MATBW1
MATCH2: COPY PL,GSL
        LESS PL,#1
        GET PL
        CALL BRACKET
        XOR #2
        JNZ MATCH9
        JMP MATBW1
; ---- forwards. Another one that opens has to be closed first
MATFW1: INC PL
        AND #63
        JNZ MATFW2
        CALL KEYQ               ; (a key is waiting: there will be another time)
        JNZ MATCH9
        LDA PL
        JNZ MATFW2
        INC PH
MATFW2: GET PL
        STA CH
        XOR SHUT
        JZ  MATFW4
        LDA CH
        XOR OPEN
        JZ  MATFW5
        LDA CH
        XOR #10
        JNZ MATFW1
        LDA PL
        XOR #<END
        JNZ MATFW3
        LDA PH
        XOR #>END
        JZ  MATCH9              ; none
MATFW3: INC MLL
        JNZ MATFW1
        INC MLH
        JMP MATFW1
MATFW5: INC DEPTH
        JZ  MATCH9              ; (256 deep is too much)
        JMP MATFW1
MATFW4: DEC DEPTH
        JNZ MATFW1
MATYES: COPY MATL,PL
MATCH9: RET MATCH
; ---- and backwards
MATBW1: LDA PL
        AND #63
        JNZ MATBW2
        CALL KEYQ
        JNZ MATCH9
        LDA PL
        JNZ MATBW2
        DEC PH
MATBW2: DEC PL
        GET PL
        STA CH
        XOR SHUT
        JZ  MATBW4
        LDA CH
        XOR OPEN
        JZ  MATBW5
        LDA CH
        XOR #10
        JNZ MATBW1
        LDA PL
        XOR #<BUF-1
        JNZ MATBW3
        LDA PH
        XOR #>BUF-1
        JZ  MATCH9
MATBW3: LESS MLL,#1
        JMP MATBW1
MATBW5: INC DEPTH
        JZ  MATCH9
        JMP MATBW1
MATBW4: DEC DEPTH
        JNZ MATBW1
        JMP MATYES
; ---- is A a bracket? A = 0: no, 1: one that opens, 2: one that closes. OPEN is the kind that it is,
;      and SHUT the other one of its pair
BRACKET:
        STA OPEN
        XOR #'('
        JZ  BRACK1
        LDA OPEN
        XOR #')'
        JZ  BRACK2
        LDA OPEN
        AND #$DF                ; ({ and } are $20 above [ and ])
        XOR #'['
        JZ  BRACK3
        LDA OPEN
        AND #$DF
        XOR #']'
        JZ  BRACK4
        LDA #0
        JMP BRACK9
BRACK1: LDM SHUT
        STI #')'
        LDA #1
        JMP BRACK9
BRACK2: LDM SHUT
        STI #'('
        LDA #2
        JMP BRACK9
BRACK3: LDA OPEN
        ADD #2
        STA SHUT
        LDA #1
        JMP BRACK9
BRACK4: LDA OPEN
        SUB #2
        STA SHUT
        LDA #2
BRACK9: RET BRACKET

; ============================================================
;  The screen
; ============================================================
; ---- Which row is the first? The one that was, if the cursor can be seen then. If it is a little
;      below, the text moves up just as far as it must. If it is far away, it comes to the middle
SEE:    LDA GSL
        SUB TOPL
        LDA GSH
        SBB TOPH
        JNC SEE2
        COPY WL,GSL             ; the cursor is above
        CALL ROWOF
        LDA PL                  ; just one row? Then it is the first now
        XOR TOPL
        JNZ SEEFAR
        LDA PH
        XOR TOPH
        JNZ SEEFAR
        COPY TOPL,RL
        JMP SEE9
SEE2:   LDA TOPL                ; is TOP still where a row starts? In a long line, what was typed may
        XOR #<BUF               ;   have moved its rows
        JNZ SEE3
        LDA TOPH
        XOR #>BUF
        JZ  SEE4
SEE3:   COPY WL,TOPL
        COPY PL,TOPL
        LESS PL,#1
        GET PL
        XOR #10
        JZ  SEE4
        CALL ROWOF
        COPY TOPL,RL
SEE4:   COPY PL,TOPL            ; which row is the cursor in?
        LDM I
        STI #0
SEE5:   CALL KEYQ               ; (a key: it goes first. TOP is still a place in the text)
        JNZ SEE9
        CALL LAY
        LDA CURC
        XOR #$FF
        JNZ SEE6
        INC I
        XOR #ROWS*2
        JNZ SEE5
        COPY WL,GSL
        CALL ROWOF
SEEFAR: COPY TOPL,RL            ; far away: 11 rows up from the cursor's
        LDM I
        STI #11
SEEF1:  CALL KEYQ
        JNZ SEE9
        LDA TOPL
        XOR #<BUF
        JNZ SEEF2
        LDA TOPH
        XOR #>BUF
        JZ  SEE9
SEEF2:  COPY WL,TOPL
        LESS WL,#1
        CALL ROWOF
        COPY TOPL,RL
        DEC I
        JNZ SEEF1
        JMP SEE9
SEE6:   LDA I                   ; on the screen, or a few rows below it
        SUB #ROWS-1
        JCZ SEE9
        STA I
        COPY PL,TOPL
SEE7:   CALL LAY
        DEC I
        JNZ SEE7
        COPY TOPL,PL
SEE9:   RET SEE

; ---- Draw what is not right yet. If a key comes, stop: DRAWN stays 0
DRAW:   CALL MATCH
        CALL SEE
        COPY PL,TOPL
        LDM NEND
        STI #0
        LDM ROW
        STI #0
DRAW1:  CALL KEYQ
        JNZ DRAWQ
        COPY DPL,PL
        LDA NEND
        JNZ DRAW2
        CALL LAY
        CALL DRAWN1
        JMP DRAW3
DRAW2:  LDM LEN                 ; below the end of the text
        STI #0
DRAW3:  LDA ROW
        CALL ROWEQ
        JZ  DRAW9
        LDA ROW                 ; This row is not right. (The last one can only be written anew)
        XOR #ROWS-1
        JZ  DRAW8
; Is what belongs here already on the screen, one row further down? Then a line has gone from the text, or it
; has moved up. Take this row out, and the terminal moves up all that is below
        LDA LEN
        JZ  DRAW5
        LDA ROW
        ADD #1
        CALL ROWEQ
        JNZ DRAW5
        CALL ROWOUT
        JMP DRAW9
; Or does what stands here belong in the next row? Then a line is new. Put a row in, and all that is below
; moves down
DRAW5:  LDA NEND
        JNZ DRAW8
        LDA ROW
        CALL ROWAT
        LDA OLDLEN
        JZ  DRAW8               ; (an empty row is not worth it)
        COPY PL,NPL
        CALL LAY
        LDA ROW
        CALL ROWEQ
        STA I
        COPY PL,DPL             ; (this row again: ROWBUF has the next one in it)
        CALL LAY
        CALL DRAWN1
        LDA I
        JNZ DRAW8
        CALL ROWIN
DRAW8:  CALL ROWOUTS
DRAW9:  COPY PL,NPL
        INC ROW
        XOR #ROWS
        JNZ DRAW1
        CALL STATUS
        CALL PLAIN
        CALL PLACEC
        LDM DRAWN
        STI #1
        JMP DRAWQ9
DRAWQ:  CALL PLAIN
DRAWQ9: RET DRAW
; ---- note what LAY said of this row
DRAWN1: COPY NPL,PL
        LDA ENDT
        STA NEND
        LDA CURC
        XOR #$FF
        JZ  DRAWN2
        LDA CURC
        STA CCOL
        LDA ROW
        STA CROW
DRAWN2: RET DRAWN1

; ---- Q = where in SCR the row A of the screen is, and OLDLEN = how many of its columns are filled
ROWAT:  ADD #MAP                ; (this leaves the carry at 0)
        LML A,#$FE
        LDA M+
        SHR A                   ; two rows are in a page: the carry says which half
        STA QH
        LDA #0
        SHR A                   ; (the carry comes in at the top: 0 or $80)
        STA QL
        LDA QH
        ADD #>SCR
        STA QH
        LDA QL
        ADD #SLEN
        LDM QH
        LMP
        LDA M+
        STA OLDLEN
        RET ROWAT
; ---- is ROWBUF what the terminal shows in row A? A = 0: yes
ROWEQ:  CALL ROWAT
        LDA OLDLEN
        XOR LEN
        JNZ ROWEQ9
        LDA LEN
        JZ  ROWEQ9
        LDM COL
        STI #0
ROWEQ1: GET QL
        LML COL,#ROWBUF
        XOR M+
        JNZ ROWEQ9
        INC QL
        INC COL
        XOR LEN
        JNZ ROWEQ1
ROWEQ9: RET ROWEQ

; ---- send row ROW: what is in ROWBUF and not on the screen, and then clear what is left of it
ROWOUTS:
        LDM COL
        STI #0
        LDA LEN
        STA DEST
        CALL DIFF
        LDA ROW
        CALL ROWAT
        LDA LEN
        SUB OLDLEN
        JNC ROWOS2
        LDA LEN
        STA COL
        CALL PLAIN
        CALL GOTO
        CALL ESC
        LDA #'K'
        CALL TX
        LDA LEN
        ADDS QL
ROWOS1: LDA QL+
        LMP
        STI #' '
        INC QL
        INC COL
        XOR OLDLEN
        JNZ ROWOS1
ROWOS2: LDA ROW
        CALL ROWAT
        LDA QL
        ADD #SLEN
        STA QL
        PUT QL,LEN
        RET ROWOUTS
; ---- from column COL up to DEST, in row ROW: send what is different
DIFF:   LDA COL
        XOR DEST
        JZ  DIFF9
        LDA ROW
        CALL ROWAT
        LDA COL
        ADDS QL
DIFF1:  LML COL,#ROWBUF
        LDA M+
        STA CH
        GET QL
        XOR CH
        JZ  DIFF2
        PUT QL,CH
        CALL MOVEC
        LML COL,#ROWBUF
        LDA M+
        CALL SENDC
DIFF2:  INC QL
        INC COL
        XOR DEST
        JNZ DIFF1
DIFF9:  RET DIFF
; ---- the terminal's cursor goes to ROW and COL. If it is in that row already and only a little to the left,
;      to send the letters between again is shorter
MOVEC:  LDA TR
        XOR ROW
        JNZ MOVEC5
MOVEC1: LDA COL
        SUB TC
        JZ  MOVEC9
        JC  MOVEC5
        SUB #5
        JNC MOVEC5
        LML TC,#ROWBUF
        LDA M+
        CALL SENDC
        JMP MOVEC1
MOVEC5: CALL GOTO
MOVEC9: RET MOVEC
; ---- ESC [ row ; column H
GOTO:   CALL ESC
        LDA ROW
        STA TR
        ADD #1
        CALL TWO
        LDA #';'
        CALL TX
        LDA COL
        STA TC
        ADD #1
        CALL TWO
        LDA #'H'
        CALL TX
        RET GOTO
; ---- the cursor, when all is drawn
PLACEC: LDA CROW
        STA ROW
        LDA CCOL
        STA COL
        LDA TR
        XOR ROW
        JNZ PLACE1
        LDA TC
        XOR COL
        JZ  PLACE2
PLACE1: CALL GOTO
PLACE2: RET PLACEC
; ---- send the character that a byte of ROWBUF stands for. These are dark on light:
;       0 to 31         the letter 64 above: the control characters, [ and ], and the mark
;       127             ?
;       $88 and $89     ( and ), which are $60 below
;       $9B and $9D     { and }, which are $20 below
;      and in the last row of the screen all of them are
SENDC:  STA T
        LDA ROW
        XOR #ROWS
        JZ  SENDC4
        LDA T
        SUB #32
        JC  SENDC4
        SUB #95
        JC  SENDC3
        SUB #33
        JC  SENDC4
SENDC3: CALL PLAIN
        JMP SENDC5
SENDC4: LDA ATT
        JNZ SENDC5
        INC ATT
        CALL ESC
        LDA #'7'
        CALL TX
        LDA #'m'
        CALL TX
SENDC5: LDA T
        SUB #32
        JC  SENDC6
        SUB #95
        JC  SENDC8
        JZ  SENDC7
        SUB #33
        JNC SENDC8
        LDA T
        SUB #$20
        STA T
        SUB #$70
        JNC SENDC8              ; { and }
        LDA T
        SUB #$40
        STA T
        JMP SENDC8
SENDC6: LDA T
        ADD #64
        STA T
        JMP SENDC8
SENDC7: LDM T
        STI #'?'
SENDC8: LDA T
        CALL TX
        INC TC
        XOR #80                 ; After the last column terminals differ: some go to the next row at
        JNZ SENDC9              ;   once, and some wait. So nobody knows where it is now
        LDM TR
        STI #$FF
SENDC9: RET SENDC
PLAIN:  LDA ATT
        JZ  PLAIN1
        LDM ATT
        STI #0
        CALL ESC
        LDA #'0'
        CALL TX
        LDA #'m'
        CALL TX
PLAIN1: RET PLAIN
; ---- ESC [
ESC:    LDA #27
        CALL TX
        LDA #'['
        CALL TX
        RET ESC
; ---- a number up to 99
TWO:    STA T2
        LDM T
        STI #'0'
TWO1:   LDA T2
        SUB #10
        JC  TWO2
        STA T2
        INC T
        JMP TWO1
TWO2:   LDA T
        XOR #'0'
        JZ  TWO3
        LDA T
        CALL TX
TWO3:   LDA T2
        ADD #'0'
        CALL TX
        RET TWO

; ---- Take row ROW out of the screen. All that is below moves up, the bottom line too, so an empty row is
;      put in above that one, and it is back where it was. And the other way round. Terminals can be told
;      to move only a part of the screen, but Robb's, Picoterm, does not know that. These two it knows
ROWOUT: CALL PLAIN
        LDA ROW
        STA CNT
        LDM COL
        STI #0
        CALL GOTO
        CALL ESC
        LDA #'M'
        CALL TX
        LDM ROW
        STI #ROWS-1
        CALL GOTO
        CALL ESC
        LDA #'L'
        CALL TX
        LDA CNT                 ; the same in MAP: only its cells move, and not the rows themselves
        STA ROW
        ADD #MAP
        STA QL
        LML QL
        LDA M+
        STA CNT
ROWOU1: LDA QL
        ADD #1
        LML A,#$FE
        LDA M+
        STA (QL)
        INC QL
        XOR #MAP+ROWS-1
        JNZ ROWOU1
        LDA CNT
        STA (QL)
        CALL ROWCLR
        LDM TR
        STI #$FF
        RET ROWOUT
ROWIN:  CALL PLAIN
        LDA ROW
        STA CNT
        LDM COL
        STI #0
        LDM ROW
        STI #ROWS-1
        CALL GOTO
        CALL ESC
        LDA #'M'
        CALL TX
        LDA CNT
        STA ROW
        CALL GOTO
        CALL ESC
        LDA #'L'
        CALL TX
        LDM QL
        STI #MAP+ROWS-1
        LML QL
        LDA M+
        STA CNT
ROWIN1: LDA QL
        SUB #1
        LML A,#$FE
        LDA M+
        STA (QL)
        DEC QL
        SUB #MAP
        XOR ROW
        JNZ ROWIN1
        LDA CNT
        STA (QL)
        CALL ROWCLR
        LDM TR
        STI #$FF
        RET ROWIN
; ---- row CNT of SCR is empty now
ROWCLR: LDA CNT
        ADD #0                  ; (the carry is 0)
        SHR A
        STA QH
        LDA #0
        SHR A
        STA QL
        LDA QH
        ADD #>SCR
        STA QH
        LDA QL+
        LMP
        LDA #TENTHS-80
ROWCL1: STI #' '
        ADD #1
        JNZ ROWCL1
        STI #0                  ; (SLEN)
        RET ROWCLR
; ---- clear the whole screen
CLS:    LDM ATT
        STI #1
        CALL PLAIN
        CALL ESC
        LDA #'2'
        CALL TX
        LDA #'J'
        CALL TX
        LDM TR
        STI #$FF
        LDM CNT
        STI #24
CLS1:   CALL POLL
        DEC CNT
        CALL ROWCLR
        LDA CNT
        ADD #MAP
        STA QL
        LDA CNT
        STA (QL)
        JNZ CLS1
        LML #<SCR+2944,#>SCR+2944       ; The bottom line is dark on light, its blanks too. So none of it is right
        LDA #TENTHS-80                  ;   yet: $80 is the code of nothing. (2944 is 23 times 128)
CLS2:   STI #$80
        ADD #1
        JNZ CLS2
        RET CLS

; ============================================================
;  The bottom line
; ============================================================
; ---- the file, if it is saved, the line, the column, and the keys that matter most. Or, in place of
;      the keys, what there is to say
STATUS: CALL BLANK
        LDM COL
        STI #1
        LML #NAME,#HDR
        LDA M+
        JZ  STAT1
        LDM QL
        STI #NAME
        STI #HDR
        CALL WORDS
        JMP STAT2
STAT1:  LDM QL
        STI #<M_NONAME
        STI #>M_NONAME
        CALL WORDS
STAT2:  LDM COL
        STI #14
        LML #MODF,#HDR
        LDA M+
        JZ  STAT3
        LDM QL
        STI #<M_UNSAVED
        STI #>M_UNSAVED
        CALL WORDS
        JMP STAT4
STAT3:  LDM QL
        STI #<M_ISSAVED
        STI #>M_ISSAVED
        CALL WORDS
STAT4:  LDM COL
        STI #25
        LDM QL
        STI #<M_LINE
        STI #>M_LINE
        CALL WORDS
        COPY N0,LNL
        CALL NUMBER
        LDM COL
        STI #36
        LDM QL
        STI #<M_COL
        STI #>M_COL
        CALL WORDS
        COPY WL,GSL             ; how far the cursor is into its line
        CALL LSTART
        LDA GSL
        SUB PL
        STA N0
        LDA GSH
        SBB PH
        STA N1
        MORE N0,#1
        CALL NUMBER
        LDM COL
        STI #46
        LDA MSGH
        JNZ STAT6
        LDA MATH                ; the other bracket is not on the screen? Say where it is
        JZ  STAT5
        LDA MATL
        SUB TOPL
        LDA MATH
        SBB TOPH
        JC  STATBR
        LDA NEND
        JNZ STAT5
        LDA MATL                ; (NP is what would come after the last row)
        SUB NPL
        LDA MATH
        SBB NPH
        JNC STATBR
STAT5:  LDM QL
        STI #<M_KEYS
        STI #>M_KEYS
        CALL WORDS
        JMP STAT9
STAT6:  COPY QL,MSGL
        CALL WORDS
        LDA MSGL
        XOR #<M_BIG
        JNZ STAT9
        LDA MSGH
        XOR #>M_BIG
        JNZ STAT9
        COPY N0,BIG0            ; (how big it is)
        LDA BIG2
        STA N2
        CALL NUMBER/NUMB3
        LDM QL
        STI #<M_BIG2
        STI #>M_BIG2
        CALL WORDS
        JMP STAT9
STATBR: LDM QL
        STI #<M_ISIN
        STI #>M_ISIN
        CALL WORDS
        LDA SHUT
        LML COL,#ROWBUF
        STA M+
        INC COL
        LDM QL
        STI #<M_ISIN2
        STI #>M_ISIN2
        CALL WORDS
        COPY N0,MLL
        CALL NUMBER
STAT9:  CALL BOTTOM
        RET STATUS
; ---- ROWBUF is the bottom line. Send it. (Not its last column: on some terminals the screen would move up)
BOTTOM: LDM ROW
        STI #ROWS
        LDM COL
        STI #0
        LDM DEST
        STI #79
        CALL DIFF
        RET BOTTOM
; ---- ROWBUF is all blank
BLANK:  LML #0,#ROWBUF
        LDA #TENTHS-80
BLANK1: STI #' '
        ADD #1
        JNZ BLANK1
        RET BLANK
; ---- the text at Q goes to ROWBUF, from COL on, up to its 0
WORDS:  GET QL
        JZ  WORDS2
        CALL SAFE
        LML COL,#ROWBUF
        STA M+
        INC COL
        INC QL
        JNZ WORDS
        INC QH
        JMP WORDS
WORDS2: RET WORDS
; ---- a byte of a name, as LAY would show it
SAFE:   STA CH
        SUB #127
        JC  SAFE1
        SUB #33
        JNC SAFE1
        LDA #127
        JMP SAFE2
SAFE1:  LDA CH
SAFE2:  RET SAFE
; ---- the number N goes to ROWBUF. It is divided by 10 again and again: the digits come last first
NUMBER: LDM N2
        STI #0
NUMB3:  LDM DP                  ; (CALL NUMBER/NUMB3: one of three bytes)
        STI #DIGITS
NUMB4:  CALL POLL
        LDM REM
        STI #0
        LDM CNTL
        STI #TENTHS-24
NUMB5:  LDA N0                  ; N and REM move left, a bit at a time,
        ADDS N0
        LDA N1
        ADCS N1
        LDA N2
        ADCS N2
        LDA REM
        ADCS REM
        SUB #10                 ;   and where 10 goes into REM, a 1 goes into N
        JC  NUMB6
        STA REM
        INC N0
NUMB6:  INC CNTL
        JNZ NUMB5
        LDA REM
        ADD #'0'
        STA (DP)
        INC DP
        LDA N0
        OR  N1
        OR  N2
        JNZ NUMB4
NUMB7:  POP DP
        LML COL,#ROWBUF
        STA M+
        INC COL
        LDA DP
        XOR #DIGITS
        JNZ NUMB7
        RET NUMBER

; ---- Let a line be typed at the bottom, after the words at ASK. A = 0: Esc was pressed.
;      What is in FLD already can be kept, or rubbed out with Backspace. A letter takes the place of all of it
PROMPT: LDM FRESH
        STI #1
PROMP1: CALL BLANK
        LDM COL
        STI #1
        COPY QL,ASKL
        CALL WORDS
        LDM QL
        STI #0
PROMP2: LDA QL
        XOR FLDN
        JZ  PROMP3
        CALL FLDGET
        CALL SAFE
        LML COL,#ROWBUF
        STA M+
        INC COL
        INC QL
        JMP PROMP2
PROMP3: LDM CROW
        STI #ROWS
        LDA COL
        STA CCOL
        CALL BOTTOM
        CALL PLAIN
        CALL PLACEC
        CALL WAITK
        XOR #27
        JZ  PROMP9
        LDA CH
        XOR #13
        JZ  PROMP8
        LDA CH
        XOR #6                  ; (Ctrl-F twice finds the next)
        JZ  PROMP8
        LDA CH
        XOR #8
        JZ  PROMP6
        LDA CH
        XOR #127
        JZ  PROMP6
        LDA CH
        SUB #32
        JC  PROMP1
        LDA FRESH
        JZ  PROMP4
        LDM FLDN
        STI #0
PROMP4: LDA FLDN
        XOR FLDMAX
        JZ  PROMP1
        LDA FLDMAX              ; a name? What is typed of it becomes capitals, as in FILES. (CH is the letter)
        XOR #12
        JNZ PROMP7
        LDA CH
        CALL UPPER
PROMP7:
        LDA FLDN
        STA QL
        CALL FLDPUT
        INC FLDN
PROMP5: LDM FRESH
        STI #0
        JMP PROMP1
PROMP6: LDA FLDN
        JZ  PROMP1
        DEC FLDN
        JMP PROMP5
PROMP8: LDA #1
PROMP9: RET PROMPT
; ---- letter QL of FLD, and CH
FLDGET: LDA QL
        ADD #<FLD
        LML A,#>FLD
        LDA M+
        STA CH
        RET FLDGET
FLDPUT: LDA QL
        ADD #<FLD
        STA T
        LDA CH
        LML T,#>FLD
        STA M+
        RET FLDPUT
; ---- ask what is at ASK. A = 1: yes, 0: no
ASKYN:  CALL TELL
        LDM CROW
        STI #ROWS
        LDM CCOL
        STI #78
        CALL PLACEC
ASKYN1: CALL WAITK
        CALL UPPER
        XOR #'Y'
        JZ  ASKYN2
        LDA CH
        XOR #'N'
        JZ  ASKYN9
        LDA CH
        XOR #27
        JNZ ASKYN1
        JMP ASKYN9
ASKYN2: LDA #1
ASKYN9: RET ASKYN
; ---- say it, and do not wait
TELL:   CALL BLANK
        LDM COL
        STI #1
        COPY QL,ASKL
        CALL WORDS
        CALL BOTTOM
        CALL PLAIN
        RET TELL

; ============================================================
;  Keys coming in, and bytes going out
; ============================================================
; ---- The UART holds 16 keys. RING holds 255 more, and every loop here that can take long calls
;      this, the card's too, so nothing that is typed is lost. If RING is full the keys stay in the UART, and
;      that tells the terminal to wait
POLL:   LDA LSR
        AND #1
        JZ  POLL9
        LDA RIN
        ADD #1
        XOR ROUT
        JZ  POLL9
        LDA RBR
        LML RIN,#RING
        STA M+
        INC RIN
        JMP POLL
POLL9:  RET POLL
; ---- A = 0: no key is waiting
KEYQ:   CALL POLL
        LDA RIN
        XOR ROUT
        RET KEYQ
; ---- take a key out of RING, into A and CH
TAKE:   LML ROUT,#RING
        LDA M+
        STA CH
        INC ROUT
        LDA CH
        RET TAKE
; ---- wait for a key
WAITK:  CALL KEYQ
        JNZ WAITK1
IDLE2:  JMP WAITK
WAITK1: CALL KEY
        RET WAITK
; ---- A key is waiting: which is it? A and CH = its code.
;
;      The arrows, and Home, End and the like, come as a row of bytes: ESC, then [, then more. The key
;      Esc comes as ESC alone. What tells them apart is time. The bytes of a row follow each other in
;      87 millionths of a second, or, over USB, in some thousandths. Nobody types that fast. So
;      after ESC this waits 50 thousandths for another byte. None: it was the key
KEY:    CALL TAKE
        XOR #10                 ; LF just after CR is not another Enter
        JNZ KEY1
        LDA PREVK
        XOR #13
        JZ  KEY0
        LDM CH                  ; (PREVK is not 13, and so the next LF counts too)
        STI #13
        JMP KEY9
KEY0:   LDM PREVK
        STI #0
KEYNO:  LDM CH                  ; nothing: a key that does nothing
        STI #0
        JMP KEY9
KEY1:   LDA CH
        XOR #27
        JNZ KEY8
        CALL SOON
        JZ  KEYESC
        CALL TAKE
        XOR #'['
        JZ  KEY2
        LDA CH
        XOR #'O'
        JZ  KEY2
        DEC ROUT                ; it was Esc, and now another key: that one waits
KEYESC: LDM CH
        STI #27
        JMP KEY8
KEY2:   LDM PREVK               ; ESC [ n ~, or ESC [ and a letter
        STI #0
        STI #0                  ; (KN)
KEY3:   CALL SOON
        JZ  KEYNO
        CALL TAKE
        SUB #64
        JNC KEY5
        LDA CH
        SUB #'0'
        JC  KEY3
        SUB #10
        JNC KEY3
        LDA KN
        JZ  KEY4
        LDM CH                  ; (two digits: none that we know)
        STI #'9'
KEY4:   LDA CH
        STA KN
        JMP KEY3
KEY5:   LDA CH
        XOR #'~'
        JZ  KEY6
        LDA CH
        XOR #'A'
        JZ  KEYUP
        LDA CH
        XOR #'B'
        JZ  KEYDN
        LDA CH
        XOR #'C'
        JZ  KEYRT
        LDA CH
        XOR #'D'
        JZ  KEYLT
        LDA CH
        XOR #'H'
        JZ  KEYHM
        LDA CH
        XOR #'F'
        JZ  KEYEN
        JMP KEYNO
KEY6:   LDA KN
        XOR #'1'
        JZ  KEYHM
        LDA KN
        XOR #'7'
        JZ  KEYHM
        LDA KN
        XOR #'4'
        JZ  KEYEN
        LDA KN
        XOR #'8'
        JZ  KEYEN
        LDA KN
        XOR #'3'
        JZ  KEYDL
        LDA KN
        XOR #'5'
        JZ  KEYPU
        LDA KN
        XOR #'6'
        JZ  KEYPD
        JMP KEYNO
KEYUP:  LDM CH
        STI #UPK
        JMP KEY9
KEYDN:  LDM CH
        STI #DOWNK
        JMP KEY9
KEYRT:  LDM CH
        STI #RIGHTK
        JMP KEY9
KEYLT:  LDM CH
        STI #LEFTK
        JMP KEY9
KEYHM:  LDM CH
        STI #HOMEK
        JMP KEY9
KEYEN:  LDM CH
        STI #ENDK
        JMP KEY9
KEYDL:  LDM CH
        STI #DELK
        JMP KEY9
KEYPU:  LDM CH
        STI #PGUPK
        JMP KEY9
KEYPD:  LDM CH
        STI #PGDNK
        JMP KEY9
KEY8:   LDA CH
        STA PREVK
KEY9:   LDA CH
        RET KEY
; ---- does another byte come within 50 thousandths of a second? A = 0: no
SOON:   LDM TMR
        STI #0
        STI #TENTHS-40          ; (40 times 256 times round. Once is 36 steps)
SOON1:  CALL KEYQ
        JNZ SOON9
        INC TMR
        JNZ SOON1
        INC TMR+1
        JNZ SOON1
SOON9:  RET SOON
; ---- send the byte in A. Keys that come meanwhile are kept
TX:     STA TXC
TX1:    CALL POLL
        LDA LSR
        AND #$20
        JZ  TX1
        LDA TXC
        STA RBR
        RET TX

; ============================================================
;  Files. The card's layout is in docs/sd-card.md. An entry of the directory has a name and a length, and
;  file n lies in a place of its own, 128K for each
; ============================================================
; ---- Ctrl-O: the list of files. From here on the old text is still there, until another is chosen
OPENF:  LML #MODF,#HDR
        LDA M+
        JZ  LIST
        LDM ASKL
        STI #<A_DROP
        STI #>A_DROP
        CALL ASKYN
        JZ  MAIN
LIST:   LDM ASKL
        STI #<A_READ
        STI #>A_READ
        CALL TELL
        CALL SDMNT
        LDM NF                  ; INDEX = the entries that are in use, from 1 on
        STI #0
LIST1:  LML DOFF,#>SDBUF
        LDA M+
        JZ  LIST2
        INC NF
        LDA SLOT
        LML NF,#INDEX
        STA M+
LIST2:  CALL SDNXT
        JNZ LIST1
        LDM LSEC                ; (SDNXT has read on past the last sector of the directory)
        STI #$FF
        LDM LISTM
        STI #1
        LDM LK                  ; the first file is chosen, or "new text" if there is none
        STI #0
        LDA NF
        JZ  LIST3
        INC LK
; ---- a screen of the list
LIST3:  LDM LTOP
        STI #0
LIST4:  LDA LK
        SUB LTOP
        SUB #FILES
        JC  LIST5
        LDA #FILES
        ADDS LTOP
        JMP LIST4
LIST5:  CALL CLS
        CALL BLANK
        LDM COL
        STI #0
        LDM QL
        STI #<L_TITLE
        STI #>L_TITLE
        CALL WORDS
        CALL FOLDAT             ; and the folder's name
        LDA FI
        STA QL
        LDM QH
        STI #>FOLDT
        CALL WORDS
        LDA COL
        STA DEST
        LDM ROW
        STI #0
        LDM COL
        STI #0
        CALL DIFF
        LDM LJ
        STI #0
LIST6:  LDA LTOP
        ADD LJ
        JC  LIST7
        STA T
        LDA NF
        SUB T
        JC  LIST7
        LDA T
        CALL LCELL
        INC LJ
        XOR #FILES
        JNZ LIST6
; ---- wait for a key
LIST7:  LDM ASKL
        STI #<A_LIST
        STI #>A_LIST
        CALL TELL
        LDA #'>'
        CALL LMARK
        CALL PLAIN
        LDA ROW
        STA CROW
        LDA LC
        ADD #2
        STA CCOL
        CALL PLACEC
        CALL WAITK
        LDA LK
        STA LJ                  ; (the one that was chosen)
        LDA CH
        XOR #13
        JZ  LOPEN
        LDA CH
        XOR #15                 ; (Ctrl-O again reads the card again: it may be another one)
        JZ  LIST
        LDA CH
        XOR #9
        JZ  LTAB
        LDA CH
        XOR #27
        JZ  LBACK
        LDA CH
        XOR #RIGHTK
        JZ  LRIGHT
        LDA CH
        XOR #LEFTK
        JZ  LLEFT
        LDA CH
        XOR #DOWNK
        JZ  LDOWN
        LDA CH
        XOR #UPK
        JZ  LUP
        LDA CH
        XOR #PGDNK
        JZ  LPGDN
        LDA CH
        XOR #PGUPK
        JZ  LPGUP
        LDA CH
        XOR #HOMEK
        JZ  LHOME
        LDA CH
        XOR #ENDK
        JZ  LEND
        JMP LIST7
LTAB:   CALL FOLDAT             ; Tab: the next folder. After the last comes the first
        LDA #5
        ADDS FI
        XOR #<FOLDTN
        JNZ LTAB1
        LDM FI
        STI #<FOLDT
LTAB1:  LDA FI
        ADD #4
        LML A,#>FOLDT
        LDA M+
        STA FOLDER
        JMP LIST
LBACK:  CALL TEXTAG
        JMP MAIN
LRIGHT: LDA #1
        JMP LFWD
LDOWN:  LDA #5
        JMP LFWD
LPGDN:  LDA #FILES
LFWD:   ADD LK                  ; so many on, or to the last
        JC  LEND
        STA T
        LDA NF
        SUB T
        JC  LEND
        LDA T
        JMP LGO
LLEFT:  LDA #1
        JMP LBWD
LUP:    LDA #5
        JMP LBWD
LPGUP:  LDA #FILES
LBWD:   STA T
        LDA LK
        SUB T
        JNC LGO
LHOME:  LDA #0
        JMP LGO
LEND:   LDA NF
LGO:    STA T
        LDA #' '                ; the mark goes from the old one
        CALL LMARK
        LDA T3
        STA LK
        SUB LTOP
        JC  LIST3
        SUB #FILES
        JNC LIST3
        JMP LIST7
; ---- the text is on the screen again, and not the list
TEXTAG: LDM LISTM
        STI #0
        CALL CLS
        RET TEXTAG
; ---- ROW and LC = where on the screen number A of the list is. (A is LTOP or above)
LWHERE: SUB LTOP
        LDM ROW
        STI #2
        LDM LC
        STI #0
LWHER1: SUB #5
        JC  LWHER2
        STA CNT
        INC ROW
        LDA CNT
        JMP LWHER1
LWHER2: ADD #5
        ADD A
        ADD A
        ADD A
        ADD A
        STA LC
        RET LWHERE
; ---- put the character in A in front of the chosen file
LMARK:  STA T2
        LDA T                   ; (T is wanted again after this)
        STA T3
        LDA LK
        CALL LWHERE
        LDA T2
        LML LC,#ROWBUF
        STA M+
        LDA LC
        STA COL
        ADD #1
        STA DEST
        CALL DIFF
        RET LMARK
; ---- write number A of the list
LCELL:  STA T3
        CALL LWHERE
        CALL BLANK
        LDA LC
        ADD #2
        STA COL
        LDA T3
        JNZ LCELL1
        LDM QL
        STI #<L_NEW
        STI #>L_NEW
        CALL WORDS
        JMP LCELL2
LCELL1: LML T3,#INDEX
        LDA M+
        CALL ENTRY
        LDA DOFF
        STA QL
        LDM QH
        STI #>SDBUF
        CALL WORDS
LCELL2: LDA COL
        STA DEST
        LDA LC
        STA COL
        CALL DIFF
        RET LCELL
; ---- DOFF = where in SDBUF the entry A of the directory is. Its sector is read, if it is not there
ENTRY:  ADD #0                  ; (the carry is 0)
        STA T
        SHR A                   ; entry n is in sector n / 16, at 16 times what is left
        SHR A
        SHR A
        SHR A
        AND #15
        STA DSEC
        LDA T
        ADD A
        ADD A
        ADD A
        ADD A
        STA DOFF
        LDA DSEC
        XOR LSEC
        JZ  ENTRY1
        LDA DSEC
        STA LSEC
        CALL SDDIO/SDDRD
ENTRY1: RET ENTRY

; ---- Enter: open the one that is chosen
LOPEN:  LDA LK
        JZ  LNEW
        LML LK,#INDEX
        LDA M+
        STA FREE
        LDM ASKL
        STI #<A_READ
        STI #>A_READ
        CALL TELL
        CALL SDMNT              ; (it may be another card by now)
        LDM LSEC
        STI #$FF
        LDA FREE
        CALL ENTRY
        LML DOFF,#>SDBUF
        LDA M+
        JZ  LGONE
        LDA DOFF                ; Q = the entry's length: three bytes, from its 14th on
        ADD #13
        STA QL
        LDM QH
        STI #>SDBUF
        GET QL
        STA BIG0
        INC QL
        GET QL
        STA BIG1
        INC QL
        GET QL
        STA BIG2
        JNZ LBIG
        LDA #<MOST              ; does it fit?
        SUB BIG0
        LDA #>MOST
        SBB BIG1
        JC  LBIG
        LDM LOADING             ; from here on the old text is gone
        STI #1
        LML #MODF,#HDR
        STI #0
        LDA DOFF                ; its name
        STA QL
        LDM CNT
        STI #0
LOPEN1: GET QL
        STA CH
        LDA CNT
        ADD #NAME
        STA T
        LDA CH
        LML T,#HDR
        STA M+
        INC QL
        INC CNT
        XOR #13
        JNZ LOPEN1
        LML #NAME+12,#HDR
        STI #0
        LDA FOLDER
        LML #FOLDH,#HDR
        STA M+
        LDM GSL                 ; the text goes to the upper end, with the cursor before it
        STI #<BUF
        STI #>BUF
        LDA #<END
        SUB BIG0
        STA GEL
        STA PL
        LDA #>END
        SBB BIG1
        STA GEH
        STA PH
        LDA FREE
        STA C3
        LDM C4
        STI #0
LOPEN2: LDA PL
        XOR #<END
        JNZ LOPEN3
        LDA PH
        XOR #>END
        JZ  LOPEN9
LOPEN3: LDA #0
        CALL SDIO
        INC C4
        LDM QL
        STI #<SDBUF
        STI #>SDBUF
LOPEN4: LDA PL                  ; from SDBUF to P, up to the end of either
        XOR #<END
        JNZ LOPEN5
        LDA PH
        XOR #>END
        JZ  LOPEN9
LOPEN5: GET QL
        STA CH
        PUT PL,CH
        INC PL
        JNZ LOPEN6
        INC PH
LOPEN6: INC QL
        AND #63
        JNZ LOPEN4
        CALL POLL
        LDA QL
        JNZ LOPEN4
        INC QH
        XOR #>SDBUF+512
        JNZ LOPEN4
        JMP LOPEN2
LOPEN9: CALL SDDIO/SDDRD        ; is the card still there? If it was pulled out in the middle of the last sector, the
        CALL SUMUP              ;   rest of that is junk, and nothing has said so. Now this does
        CALL COMMIT
        CALL TEXTNEW
        LDM LOADING
        STI #0
        CALL TEXTAG
        JMP MAIN
LNEW:   CALL NEWTEXT
        CALL TEXTAG
        JMP MAIN
LGONE:  CALL TEXTAG
        SAY M_NOF
        JMP MAIN
LBIG:   CALL TEXTAG
        SAY M_BIG
        JMP MAIN

; ---- Ctrl-S and Ctrl-A: save. The file is written to a free place, and gets its name when all of it is there. Only
;      then does the older one of that name go. So if the card is pulled out, the old file is there or the
;      new one, and whole
SAVE:   LML #FOLDH,#HDR         ; it is saved in its own folder, whatever the list showed since
        LDA M+
        STA FOLDER
        LML #NAME,#HDR
        LDA M+
        JZ  SAVEAS
        LDM NAMED
        STI #0
        LDM QL                  ; the name that it has
        STI #0
SAVE1:  LDA QL
        ADD #NAME
        LML A,#HDR
        LDA M+
        LML QL,#>SDNAME
        STA M+
        INC QL
        XOR #13
        JNZ SAVE1
        JMP SAVE5
SAVEAS: LML #FOLDH,#HDR
        LDA M+
        STA FOLDER
        LDM QL
        STI #0
        LDM FLDN
        STI #0
SAVEA1: LDA QL
        ADD #NAME
        LML A,#HDR
        LDA M+
        JZ  SAVEA2
        STA CH
        CALL FLDPUT
        INC QL
        INC FLDN
        JMP SAVEA1
SAVEA2: LDM FLDMAX
        STI #12
        LDM ASKL
        STI #<A_NAME
        STI #>A_NAME
        CALL PROMPT
        JZ  MAIN
        LDA FLDN
        JZ  MAIN
        LDM NAMED
        STI #0
        LDM QL
        STI #0
SAVEA3: LDM CH                  ; 13 bytes of it: 0 from its end on
        STI #0
        LDA QL
        SUB FLDN
        JNC SAVEA4
        CALL FLDGET
SAVEA4: LDA CH
        LML QL,#>SDNAME
        STA M+
        LDA QL                  ; is it another one than it has?
        ADD #NAME
        LML A,#HDR
        LDA M+
        XOR CH
        ORS NAMED
        INC QL
        XOR #13
        JNZ SAVEA3
        CALL FOLDOF             ; a name that is typed can have an ending with a folder of its own
        LML #FOLDH,#HDR
        LDA M+
        XOR FOLDER
        ORS NAMED
; ---- look through the directory once: which entry is free, and which have this name?
SAVE5:  LDM ASKL
        STI #<A_SAVING
        STI #>A_SAVING
        CALL TELL
        CALL SDMNT
        LDM FREE
        STI #0
        STI #0                  ; (NOLD)
SAVE6:  LML DOFF,#>SDBUF
        LDA M+
        JNZ SAVE7
        LDA FREE
        JNZ SAVE9
        LDA SLOT
        STA FREE
        JMP SAVE9
SAVE7:  LDA DOFF
        STA QL
        LDM CNT
        STI #0
SAVE8:  LML CNT,#>SDNAME
        LDA M+
        STA CH
        LML QL,#>SDBUF
        XOR M+
        JNZ SAVE9
        INC QL
        INC CNT
        LDA CH
        JNZ SAVE8               ; (both ended, and at the same place)
        LDA SLOT
        LML NOLD,#INDEX
        STA M+
        INC NOLD
SAVE9:  CALL SDNXT
        JNZ SAVE6
        LDA NOLD
        JZ  SAVE10
        LDA NAMED
        JZ  SAVE10
        LDM ASKL                ; the name was typed just now, and there is a file that has it
        STI #<A_OVER
        STI #>A_OVER
        CALL ASKYN
        JZ  MAIN
SAVE10: LDA FREE
        JNZ SAVE12
        LDA NOLD
        JNZ SAVE11
        SAY M_CFULL
        JMP MAIN
SAVE11: LDM ASKL                ; the card is full, so the only place is that of the old file
        STI #<A_RISK
        STI #>A_RISK
        CALL ASKYN
        JZ  MAIN
        LML #0,#INDEX
        LDA M+
        STA FREE
SAVE12: LDM ASKL
        STI #<A_SAVING
        STI #>A_SAVING
        CALL TELL
; ---- the text, a sector at a time, and a 0 after it
        LDA FREE
        STA C3
        LDM C4
        STI #0
        LDM WDONE
        STI #0
        LDM PL
        STI #<BUF
        STI #>BUF
SAVE13: LDM QL
        STI #<SDBUF
        STI #>SDBUF
SAVE14: LDA PL
        XOR GSL
        JNZ SAVE15
        LDA PH
        XOR GSH
        JNZ SAVE15
        COPY PL,GEL
SAVE15: LDM CH
        STI #0
        LDA PL
        XOR #<END
        JNZ SAVE16
        LDA PH
        XOR #>END
        JNZ SAVE16
        LDM WDONE               ; past the end: zeros
        STI #1
        JMP SAVE17
SAVE16: GET PL
        STA CH
        INC PL
        JNZ SAVE17
        INC PH
SAVE17: PUT QL,CH
        INC QL
        AND #63
        JNZ SAVE14
        CALL POLL
        LDA QL
        JNZ SAVE14
        INC QH
        XOR #>SDBUF+512
        JNZ SAVE14
        LDA #7
        CALL SDIO
        INC C4
        LDA WDONE
        JZ  SAVE13
; ---- it is all there: now the entry
        LDM LSEC
        STI #$FF
        LDA FREE
        CALL ENTRY
        LDA DOFF
        STA QL
        LDM QH
        STI #>SDBUF
        LDM CNT
        STI #0
SAVE18: LML CNT,#>SDNAME
        LDA M+
        STA CH
        PUT QL,CH
        INC QL
        INC CNT
        XOR #13
        JNZ SAVE18
        LDA #<END-BUF           ; the length: all there is room for, less the gap
        ADD GSL
        STA T
        LDA #>END-BUF
        ADC GSH
        STA CNT
        LDA T
        SUB GEL
        STA CH
        LDA CNT
        SBB GEH
        STA CNT
        PUT QL,CH
        INC QL
        PUT QL,CNT
        INC QL
        LDM CH
        STI #0
        PUT QL,CH
        LDA #7
        CALL SDDIO
; ---- and the older ones of that name go. (There can be two, if the card was pulled out just here)
SAVE19: LDA NOLD
        JZ  SAVE20
        DEC NOLD
        LML NOLD,#INDEX
        LDA M+
        STA I
        XOR FREE
        JZ  SAVE19              ; (the one that was written over)
        LDA I
        CALL ENTRY
        LML DOFF,#>SDBUF
        STI #0
        LDA DOFF                ; and its length's third byte: B8Script and BASIC do not store that one when
        ADD #15                 ;   they save a file here, so it has to be 0
        LML A,#>SDBUF
        STI #0
        LDA #7
        CALL SDDIO
        JMP SAVE19
SAVE20: LDM QL                  ; so that is its name
        STI #0
SAVE21: LML QL,#>SDNAME
        LDA M+
        STA CH
        LDA QL
        ADD #NAME
        STA T
        LDA CH
        LML T,#HDR
        STA M+
        INC QL
        XOR #13
        JNZ SAVE21
        LDA FOLDER              ;   and its folder
        LML #FOLDH,#HDR
        STA M+
        LML #MODF,#HDR
        STI #0
        SAY M_SAVED
        JMP MAIN

; ---- what the card's routines find wrong. The text stays as it is, and not saved if it was not. Only if a new
;      one was half read is there none
SDNC:   SAY M_NC
        JMP SDBAD
SDOLD:  SAY M_OLD
        JMP SDBAD
SDFAIL: SAY M_FAIL
        LML #MODF,#HDR
        LDA M+
        JZ  SDBAD
        SAY M_FAILS
        JMP SDBAD
SDNOT:  SAY M_NOT
SDBAD:  LDA LOADING
        JZ  SDBAD1
        CALL NEWTEXT
        LDM LOADING
        STI #0
SDBAD1: LDA LISTM
        JZ  MAIN
        CALL TEXTAG
        JMP MAIN

; ============================================================
;  The card
; ============================================================
        MACRO SDGET             ; what the card's routines ask of this ROM: the next byte to write
        GET QL                  ;   is the one at Q,
        JMP \1
        ENDM
        MACRO SDPUT             ;   a byte that was read goes there too,
        PUT QL,SDT
        ENDM
        MACRO SDSTEP            ;   and Q moves on after either
        CALL QON
        ENDM
        MACRO SDPTR             ;   every sector goes by way of SDBUF
        LDM QL
        STI #<SDBUF
        STI #>SDBUF
        ENDM
        MACRO SDDPTR
        ENDM
QON:    INC QL
        JNZ QON1
        INC QH
QON1:   RET QON
        MACRO SDFOLDER
        LDA FOLDER
        STA C2
        ENDM
        INCLUDE ../../shared/sd.asm
        INCLUDE ../../shared/folder-of.asm
