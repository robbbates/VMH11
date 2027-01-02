; ============================================================
;  PET.SYS: most of what makes a PET of the 6502 in ROM bank 11. It is on the card, in the folder PET, and the ROM puts it at $9800, where a
;  PET had two empty sockets. Three things call it:
;
;       the ROM         60 times a second, at HOOK. pet.asm has the other half, and says what each does
;       the PET's ROM   where it would wait for a key, and where it would talk to the wires of its disk drive: the nine JMPs from KEYS on
;       BOOT            at the start: it looks for the PET's own ROMs on the card, and starts them
;
;  The PET must not notice. So nothing here touches its memory, but for what a keyboard, a screen and a disk drive would do. There is not even
;  a cell of zero page to point with, so an address that changes is written into the instruction that uses it.
;
;  The code is 65C02's, and five codes that no 6502 has call the ROM for the card (calls.asm), with the carry on if it failed.
;  And $02 waits for a tick, half a thousandth of a second, and does then what is due.
;
;  To assemble it: python3 tools/build_pet.py
; ============================================================
TYPE    EQU     $03             ; A goes straight to the terminal
CARD    EQU     $33             ; start the card
READ    EQU     $43             ; get ready to read from sector A (high), X (low)
GET     EQU     $53             ; A = the next byte
WRITE   EQU     $63             ; get ready to write there
PUT     EQU     $73             ; A is the next byte
DONE    EQU     $93             ; finish the sector
FOLDER  EQU     $A3             ; the sectors are those of the folder A
PAST    EQU     $22             ; a tick has gone by: pet.asm says what for
TICK    EQU     $02             ; wait for a tick
HOWTO   EQU     $62             ; start once more, and show the page "how this works" first. It does not come back
OURS    EQU     $1C             ; the folder PET

; ---- the PET's cells, which its ROM and its keyboard and drive have in common
PST     EQU     $96             ; ST
PKEYS   EQU     $9E             ; how many keys wait in PBUF
PFLASH  EQU     $A7             ; 0: the cursor flashes
PDEV    EQU     $D4             ; the device it talks to
PROW    EQU     $D8             ; the cursor's line
PBUF    EQU     $026F           ; its keys, 10 at most
PNMI    EQU     $0094           ; where "READY." is
; ---- its chips
PIAFLAG EQU     $E813           ; bit 7: the beam went back to the top. Bit 0: that is an interrupt
VIACHAR EQU     $E84C           ; which characters: bit 1

; ---- the ROM's cells, in page $FE: pet.asm says what they are
RH      EQU     $FE2A
RT      EQU     $FE2B
KH      EQU     $FE2C
KTL     EQU     $FE2D
LOCK    EQU     $FE2E
JT      EQU     $FE2F
CURLN   EQU     $FE62
REVON   EQU     $FE64
VTOP    EQU     $FE65
VROWS   EQU     $FE66
WARM    EQU     $FE68
LINE    EQU     $FE6D           ; not 0: the line "Esc: how this works" is there, and nobody has pressed a key
BADAT   EQU     $FE6E           ; where a code was that is no instruction
KEYM    EQU     $FE80
HASH    EQU     $FE90
UTF     EQU     $FEA9           ; $80: the terminal is sent UTF-8
SIG2    EQU     $FEAB
UDATA   EQU     $FEF8           ; the UART
ULINE   EQU     $FEFD

SCREEN  EQU     $8000
SHADOW  EQU     $9000           ; what the terminal shows
SAVEV   EQU     $93F0           ;   and behind it 6 bytes: the PET's three ways of being interrupted, as its ROM has set them. A RESET leaves them alone
CHT     EQU     $9400           ; what it is sent for each of the 256 signs,
CHT2    EQU     $9500           ;   and the second byte of it, if it has one
RING    EQU     $9600
KEYQ    EQU     $9700
BUFS    EQU     $8400           ; three channels' buffers of 512 bytes. They are behind the screen, where a PET has nothing: there the
DIRB    EQU     $8A00           ;   screen is seen again, three times over. And here is a directory's sector
NCH     EQU     3

        ORG     $9800
        JMP     BOOT            ; $9800
        JMP     HOOK            ; $9803
        JMP     BADCODE         ; $9806
KEYS:   JMP     KEYWAIT         ; $9809: wait until PKEYS is not 0
        JMP     TALK            ; $980C: the drive's eight
        JMP     LISTEN          ; $980F
        JMP     SECOND          ; $9812
        JMP     TKSA            ; $9815
        JMP     CIOUT           ; $9818
        JMP     UNTALK          ; $981B
        JMP     UNLSN           ; $981E
        JMP     ACPTR           ; $9821
        JMP     DSTAT           ; $9824: A = the drive's error number, and X and Y where its words are. Only our own kernal asks

; ---- The keyboard: which character is on each of the 74 keys, eight to a row. 1 is SHIFT, $FF no key. Our own kernal uses it too, at $9827
MATRIX: DB      '!#%&(',$5F,$13,$1D
        DB      '"$',$27,'\)',$FF,$11,$14
        DB      'QETUO',$5E,'79'
        DB      'WRYIP',$FF,'8/'
        DB      'ADGJL',$FF,'46'
        DB      'SFHK:',$FF,'5*'
        DB      'ZCBM;',$0D,'13'
        DB      'XVN,?',$FF,'2+'
        DB      1,'@]',$FF,'>',1,'0-'
        DB      $12,'[ <',$03,$FF,'.='

; ============================================================
;  60 times a second
; ============================================================
HOOK:   PHA
        PHX
        PHY
        LDX     SPOIL           ; one line of the screen is looked at closely, each time another
        INC     HASH,X
        DEX
        BPL     HOOK1
        LDX     #24
HOOK1:  STX     SPOIL
        LDA     PART            ; an interrupt comes every 32 ticks and a part: that many 256ths
        CLC
        ADC     #PARTS
        STA     PART
        BCC     HOOK2
        INC     JT
HOOK2:  LDA     VIACHAR         ; has the program changed the characters?
        AND     #2
        CMP     CHARS
        BEQ     HOOK3
        STA     CHARS
        JSR     SIGNS
        STZ     LOCK            ; (at the start nothing was sent until now)
HOOK3:  LDA     VROWS           ; a terminal with 24 lines shows the one with the cursor, if that is the last
        CMP     #25
        BCS     HOOK6
        LDX     #0
        LDA     PROW
        BEQ     HOOK4
        CMP     #24
        BNE     HOOK6
        INX
HOOK4:  CPX     VTOP
        BEQ     HOOK6
        STX     VTOP
        JSR     REDRAW
HOOK6:  JSR     KEYBD
        LDA     $E810           ; the keys of the row that is asked for, for a PEEK: pet.asm says why
        AND     #15
        TAX
        LDA     KEYM,X
        STA     $E812
        PLY
        LDA     PIAFLAG         ; does the PET want to be interrupted? Not if $E812 has been read since: that says that it has been seen.
        BPL     HOOK7           ;   (A game whose own interrupt takes longer than a 60th of a second has to get on with the rest)
        LSR     A               ;   (And POKE 59411,60 is how a program says no,
        BCC     HOOK7
        TSX                     ;   and SEI is another: it is in the flags, which lie behind X and A on the stack)
        LDA     $0103,X
        AND     #4
        BNE     HOOK7
        PLX
        PLA
        JMP     ($FFFE)
HOOK7:  PLX
        PLA
        RTI

; ---- REDRAW: the whole screen is sent anew. The copy is made so that it agrees with the screen nowhere
REDRAW: LDX     #0
REDR1:  LDA     SCREEN,X
        EOR     #$80
        STA     SHADOW,X
        LDA     SCREEN+250,X
        EOR     #$80
        STA     SHADOW+250,X
        LDA     SCREEN+500,X
        EOR     #$80
        STA     SHADOW+500,X
        LDA     SCREEN+750,X
        EOR     #$80
        STA     SHADOW+750,X
        INX
        CPX     #250
        BNE     REDR1
        LDX     #24
REDR2:  INC     HASH,X
        DEX
        BPL     REDR2
        RTS

; ---- SIGNS: make CHT, for the characters CHARS and the terminal's set SET, and send all. The PET's sign n, for n below 64, is
;      the character n + 64, or n. From 64 on the four tables say. With bit 7 on it is the same sign in reverse, and the ROM does that.
;      In UTF-8 a sign is 2 to 4 bytes. CHT has the last but one and CHT2 the last. What comes before these follows from the first of them:
;      nothing from $C0 on, $F0 $9F from $A8 on, and $E2 below. So the ROM can do it with no table
SIGNS:  LDX     #0
        STZ     UTF
        LDA     SET
        CMP     #1
        BNE     SIGN1
        LDA     #$80
        STA     UTF
SIGN1:  TXA
        AND     #$7F
        CMP     #$40
        BCS     SIGN3
        CMP     #$1E
        BCC     SIGN2
        CMP     #$20
        BCS     SIGN8
        LSR     A               ; the arrows: a PET has them where others have ^ and _. The carry says which
        LDA     SET
        ROL     A
        TAY
        LDA     ARROWS,Y
        PHA
        LDA     ARROWS2-2,Y
        STA     CHT2,X
        PLA
        BNE     SIGN8
SIGN2:  ORA     #$40
        LDY     CHARS           ; the second characters: small letters here,
        BEQ     SIGN8
        CMP     #$41
        BCC     SIGN8
        ORA     #$20
        CMP     #'z'+1
        BCC     SIGN8
        AND     #$DF
        BNE     SIGN8
SIGN3:  LDY     CHARS           ;   and the big ones where the first have signs, and four other signs
        BEQ     SIGN6
        CMP     #$41
        BCC     SIGN6
        CMP     #$5B
        BCC     SIGN8
        LDY     #3
SIGN4:  CMP     OTHERS,Y
        BEQ     SIGN5
        DEY
        BPL     SIGN4
        BMI     SIGN6
SIGN5:  LDA     OTHER2,Y
        STA     CHT2,X
        TYA
        LDY     SET
        ORA     TIMES4,Y
        TAY
        LDA     OTHER,Y
        BNE     SIGN8
SIGN6:  AND     #$3F
        TAY
        LDA     UTF8B,Y
        STA     CHT2,X
        TYA
        LDY     SET
        ORA     TIMES64,Y
        TAY
        LDA     TABLES,Y
SIGN8:  STA     CHT,X
        INX
        BNE     SIGN1
        JMP     REDRAW

; ---- The signs $40 to $7F, four times. First the PET's own, as a new Picoterm has them: its set is NuPetSCII, and that is a PET's, moved
TABLES: DB      $C3,$C1,$C2,$C3,$C4,$C5,$C6,$C7,$C8,$C9,$CA,$CB,$CC,$CD,$CE,$CF
        DB      $D0,$D1,$D2,$D3,$D4,$D5,$D6,$D7,$D8,$D9,$DA,$DB,$DC,$DD,$DE,$DF
        DB      $20,$A1,$A2,$A3,$A4,$A5,$A6,$A7,$A8,$A9,$AA,$AB,$AC,$AD,$AE,$AF
        DB      $B0,$B1,$B2,$B3,$B4,$B5,$B6,$B7,$B8,$B9,$BA,$BB,$BC,$BD,$BE,$BF
; Unicode's: lines and blocks from U+2500 on, and 20 that are there for the old computers' sake, from U+1FB70 on ($AD and $AE)
        DB      $94,$99,$AD,$AD,$AD,$AD,$AD,$AD,$AD,$95,$95,$95,$AD,$95,$95,$AD
        DB      $AD,$97,$AD,$99,$AD,$95,$95,$97,$99,$AD,$99,$94,$AE,$94,$CF,$97
        DB      $20,$96,$96,$96,$96,$96,$96,$96,$AE,$97,$AE,$94,$96,$94,$94,$96
        DB      $94,$94,$94,$94,$96,$96,$AE,$AE,$AE,$96,$AD,$96,$96,$94,$96,$96
; the IBM PC's, which has blocks and lines, and for the rest something like it
        DB      $C4,'^',$B3,$C4,$C4,$C4,'_',$B3,$B3,$BF,$C0,$D9,$C0,'\/',$DA
        DB      $BF,$FE,'_v',$B3,$DA,'Xo&',$B3,'*',$C5,$B1,$B3,$E3,$DF
        DB      $20,$DD,$DC,$C4,'_',$B3,$B1,$B3,$B0,$DF,$DE,$C3,$DC,$C0,$BF,'_'
        DB      $DA,$C1,$C2,$B4,$DD,$DD,$DE,$DF,$DF,$DC,$D9,$DC,$DF,$D9,$DF,$B1
; and what every terminal has
        DB      '-^|---_||.',$27,$27,'L\/.'
        DB      '.O_v|.Xo&|*+:|~/'
        DB      ' [.-_|:|./]+.++_'
        DB      '++++[[]"".+.',$27,'+',$27,'%'
UTF8B:  DB      $80,$A0,$B2,$B8,$B7,$B6,$BA,$B1,$B4,$AE,$B0,$AF,$BC,$B2,$B1,$BD
        DB      $BE,$8F,$BB,$A5,$B0,$AD,$B3,$8B,$A3,$B5,$A6,$BC,$8C,$82,$80,$A5
        DB      $20,$8C,$84,$94,$81,$8F,$92,$95,$8F,$A4,$87,$9C,$97,$94,$90,$82
        DB      $8C,$B4,$AC,$A4,$8E,$8D,$88,$82,$83,$83,$BF,$96,$9D,$98,$98,$9A
TIMES64: DB     0,64,128,192
TIMES4: DB      0,4,8,12
OTHERS: DB      $5E,$5F,$69,$7A ; the signs that are others among the second characters: chequers, stripes, stripes, and a tick
OTHER:  DB      $A6,$EF,$EE,$89, $AE,$AE,$AE,$9C, $B1,'/\',$FB, ':/\v'
OTHER2: DB      $95,$98,$99,$93
ARROWS: DB      $FA,$FB, $86,$86, '^_', '^_'
ARROWS2: DB     $91,$90         ; (this is for the second set only. The others read on behind it, and nobody looks at that)
        DB      0,0,0,0

; ============================================================
;  The keys
;
;  A terminal sends characters. A PET has a board with a key for each, and its ROM looks 60 times a second which of them is down. So:
;       The PET waits for a line: READY., or INPUT. What is typed goes where the PET's own look would have put it, into PBUF. So nothing is
;                                 lost, however fast it is typed or pasted. WAITING says that it waits, or did a second ago: BASIC may take as long to put a line in its place
;       A program runs:           the character is turned into a key, and that is held down for a moment. Then GET sees it, and so does a program
;                                 that looks at cell 151, or at the board itself
;  A terminal that says when a key is let go is asked to (docs/zx81.md). As soon as one such word has come, a key is down until then
; ============================================================
HELDFOR EQU     8               ; 60ths of a second that a key is down,
HELDSTP EQU     16              ;   STOP,
HELDUP  EQU     60              ;   and one of which we will be told that it is up
HELDREP EQU     6               ;   and one that the terminal repeats

KEYWAIT: LDA    #60             ; here the PET's ROM stands while it has nothing to do
        STA     WAITING
        LDA     PKEYS
        STA     PFLASH
        BNE     KEYW9
        DB      TICK
        JMP     KEYWAIT
KEYW9:  RTS

KEYBD:  LDA     HOWWAIT         ; is the page "how this works" to come?
        BEQ     KEYB0
        DEC     HOWWAIT
        BNE     KEYB0
        DB      HOWTO
KEYB0:  LDA     GAP
        BEQ     KEYB1
        DEC     GAP
KEYB1:  LDA     HELD            ; is the key that is down still down?
        BEQ     KEYB3
        INC     AGE
        LDA     WAITING
        BNE     KEYB2
        DEC     HOLD
        BNE     KEYB3
KEYB2:  JSR     LETGO
KEYB3:  LDA     WAITING
        BEQ     KEYB4
        DEC     WAITING
KEYB4:  LDA     PEND            ; a key that had to wait comes first
        BNE     KEYB7
KEYB5:  LDX     KTL
        CPX     KH
        BEQ     KEYB8
        LDA     KEYQ,X
        INC     KTL
        LDX     #0
        STX     ESCT
        JSR     DECODE
        LDA     PEND
        BEQ     KEYB5
KEYB7:  JSR     PRESS
        LDA     PEND
        BEQ     KEYB5
        RTS
KEYB8:  LDA     ESCN            ; an Escape with nothing behind it is the key Esc: STOP
        BEQ     KEYB9
        INC     ESCT
        LDA     ESCT
        CMP     #4
        BCC     KEYB9
        STZ     ESCN
        LDA     LINE            ;   or, if it is the very first key, the page that says how this works
        BNE     ASKED
        LDA     #3
        STA     PEND
        JMP     PRESS
KEYB9:  RTS
; Esc was the very first key. The page reads the terminal's letters itself, and would take "this key is up again" for a key. So the terminal is
; told to say that no more, and the page comes an eighth of a second later, when nothing of it is on its way
ASKED:  STZ     LINE
        LDA     #8
        STA     HOWWAIT
        LDX     #<T_QUIET
        LDY     #>T_QUIET
        JMP     TELL

; ---- PRESS the key in PEND. If it can't be pressed yet it stays there
PRESS:  LDA     WAITING
        BEQ     PRESS3
        LDA     PEND
        AND     #$7F
        CMP     #3              ; STOP does nothing while a PET waits for a line
        BEQ     PRESS2
        LDX     PKEYS
        CPX     #10
        BCS     PRESS9
        LDA     PEND
        STA     PBUF,X
        INC     PKEYS
PRESS2: STZ     PEND
PRESS9: RTS
PRESS3: LDA     PEND
        LDX     HELD
        BEQ     PRESS5
        CMP     HELD
        BNE     PRESS4
        LDX     #HELDREP        ; the same again: the terminal repeats it
        LDY     TELLS
        BEQ     PRESS8
        LDX     #HELDUP
PRESS8: STX     HOLD
        STZ     PEND
        RTS
PRESS4: LDX     AGE             ; another one: the PET has to have seen the first, and then that it is up
        CPX     #3
        BCC     PRESS9
        JMP     LETGO
PRESS5: LDX     GAP
        BNE     PRESS9
        STA     HELD
        STZ     PEND
        STZ     AGE
        LDX     #HELDFOR
        CMP     #3
        BNE     PRESS6
        LDX     #HELDSTP
PRESS6: LDY     TELLS
        BEQ     PRESS7
        LDX     #HELDUP
PRESS7: STX     HOLD
        AND     #$7F            ; which key is it?
        LDX     #79
PRESSA: CMP     MATRIX,X
        BEQ     PRESSB
        DEX
        BPL     PRESSA
        RTS
PRESSB: TXA
        PHA
        AND     #7
        TAY
        PLA
        LSR     A
        LSR     A
        LSR     A
        TAX
        LDA     BITS,Y
        STA     KEYM,X
        LDA     HELD
        BPL     PRESS9
        LDA     KEYM+8          ; and SHIFT with it
        AND     #$FE
        STA     KEYM+8
        RTS
LETGO:  LDX     #9
        LDA     #$FF
LETGO1: STA     KEYM,X
        DEX
        BPL     LETGO1
        STZ     HELD
        LDA     #1
        STA     GAP
        RTS
BITS:   DB      $FE,$FD,$FB,$F7,$EF,$DF,$BF,$7F

; ---- DECODE the character A. If it makes a key, that goes to PEND: as the PET has it, with bit 7 on for SHIFT
DECODE: LDY     ESCN
        BEQ     DEC0
        JMP     DEC20
DEC0:
        CMP     #27
        BNE     DEC1
        INC     ESCN
        RTS
DEC1:   CMP     #$20
        BCS     DEC5
        LDX     #CTLN-1         ; a control key: the PET's, or ours
DEC2:   CMP     CTLS,X
        BEQ     DEC3
        DEX
        BPL     DEC2
        RTS
DEC3:   LDA     CTLK,X
        BNE     DEC4
        TXA
        ASL     A
        TAX
        JMP     (CTLDO,X)
DEC4:   JMP     DEC9
DEC5:   CMP     #'A'
        BCC     DEC9
        CMP     #'Z'+1
        BCS     DEC6
        LDX     CAPS
        BNE     DEC9
        ORA     #$80            ; a capital: SHIFT with the letter
        BNE     DEC9
DEC6:   CMP     #$60
        BCC     DEC9
        CMP     #'z'+1
        BCS     DEC7
        EOR     #$20            ; a small one: the letter
        CMP     #$40
        BNE     DEC9
        LDA     #$27            ; (` is ')
        BNE     DEC9
DEC7:   SEC                     ; { | } ~ and Delete
        SBC     #'z'+1
        TAX
        CPX     #5
        BCS     DEC10
        LDA     LASTS,X
DEC9:   LDX     SHIFTED         ; Ctrl-G came before it: SHIFT with this one
        BEQ     DEC8
        STZ     SHIFTED
        ORA     #$80
DEC8:   STA     PEND
        LDX     TOLD            ; from the first key on there is something that a RESET must not take away
        BNE     DEC8B
        INC     TOLD
        LDA     #$17
        STA     SIG2
        LDX     #5
DEC8A:  LDA     $90,X
        STA     SAVEV,X
        DEX
        BPL     DEC8A
DEC8B:  LDX     LINE            ; and the line at the right, which says how to get help, goes
        BEQ     DEC10
        STZ     LINE
        LDX     #<T_GONE
        LDY     #>T_GONE
        JMP     TELL
DEC10:  RTS
CTLS:   DB      13,8,3,18,15,9,7,12,11
CTLN    EQU     9
CTLK:   DB      13,$14,3,$12,$92,0,0,0,0
CTLDO:  DW      0,0,0,0,0,TABKEY,SHFKEY,CAPKEY,HLPKEY
LASTS:  DB      $5B,$DE,$5D,$DE,$14

TABKEY: LDX     SET             ; Tab: other signs
        INX
        CPX     #4
        BCC     TABKEY1
        LDX     #0
TABKEY1: STX    SET
        LDA     SETLO,X
        LDY     SETHI,X
        TAX
        JSR     TELL
        JMP     SIGNS
SHFKEY: INC     SHIFTED         ; Ctrl-G: SHIFT with the next one
        RTS
CAPKEY: LDA     CAPS            ; Ctrl-L: a capital is the letter too. For a listing from a PC, which has nothing but capitals
        EOR     #1
        STA     CAPS
        RTS
HLPKEY: LDX     #<T_HELP        ; Ctrl-K: the keys, at the right. Again: away
        LDA     HELP
        EOR     #1
        STA     HELP
        LDY     #>T_HELP
        CMP     #0
        BNE     HLPKEY1
        LDX     #<T_AWAY
        LDY     #>T_AWAY
HLPKEY1: JMP    TELL

; inside an Escape. ESC [ A is an arrow, and ESC [ 97 ; 1 : 3 u says that the key a was let go
DEC20:  DEY
        BNE     DEC22
        STZ     NUM
        STZ     NUM1
        STZ     SEP
        CMP     #'['
        BEQ     DEC21
        CMP     #'O'
        BEQ     DEC21
        PHA                     ; it was the key Esc, and this is another
        LDA     #0
        STA     ESCN
        PLA
        CMP     #27
        BEQ     DEC23
        JMP     DECODE
DEC23:  INC     ESCN            ; (Esc, and Esc again: the first one was STOP. The second may begin the word that the key is up)
        LDA     LINE
        BEQ     DEC23A
        JMP     ASKED
DEC23A: LDA     #3
        JMP     DEC8
DEC21:  LDA     #2
        STA     ESCN
DEC29:  RTS
DEC22:  CMP     #'0'
        BCC     DEC29
        CMP     #'9'+1
        BCS     DEC24
        AND     #15             ; a digit
        PHA
        LDA     NUM
        ASL     A
        ASL     A
        ADC     NUM
        ASL     A
        STA     NUM
        PLA
        CLC
        ADC     NUM
        STA     NUM
        RTS
DEC24:  LDX     SEP             ; the first number is over
        BNE     DEC25
        LDX     NUM
        STX     NUM1
DEC25:  CMP     #'@'
        BCS     DEC26
        STA     SEP             ; ; or :
        STZ     NUM
        RTS
DEC26:  STZ     ESCN            ; a letter ends it
        LDX     #0              ; (X is 1 if a key was let go)
        LDY     SEP
        CPY     #':'
        BNE     DEC27
        LDY     NUM
        CPY     #3
        BNE     DEC27
        INX
        STX     TELLS
DEC27:  CMP     #'u'
        BNE     DEC30
        LDA     NUM1
        CPX     #0
        BNE     DEC28
        JMP     DEC1
DEC28:  AND     #$5F            ; let go. Is it the letter that is down? If that is no letter, it must be this one: a 1 may have
        STA     NUM             ;   been a ! with SHIFT
        LDA     HELD
        AND     #$7F
        CMP     #'A'
        BCC     DEC2A
        CMP     #'Z'+1
        BCS     DEC2A
        CMP     NUM
        BNE     DEC29
DEC2A:  LDA     HELD
        BEQ     DEC29
        LDX     AGE             ; (the PET has to have seen it: a moment more)
        CPX     #3
        BCC     DEC2B
        JMP     LETGO
DEC2B:  LDA     #3
        STA     HOLD
        RTS
DEC30:  CPX     #0              ; an arrow, or a key with a name
        BNE     DEC2A
        LDX     #0
        CMP     #'~'
        BNE     DEC31
        LDA     NUM1
DEC31:  CMP     NAMED,X
        BEQ     DEC32
        INX
        CPX     #NAMEDN
        BNE     DEC31
        RTS
DEC32:  LDA     NAMEDK,X
        JMP     DEC9
NAMED:  DB      'ABCDHF',1,7,4,8,2,3
NAMEDN  EQU     12
NAMEDK: DB      $91,$11,$1D,$9D,$13,$93,$13,$13,$93,$93,$94,$14

; ---- TELL: the text at Y (high) X (low), up to a 0, goes to the terminal, and not onto the PET's screen. $80 + n in it is line n, right of
;      the PET's screen: ESC [ n ; 46 H
TELL:   STX     TELL1+1
        STY     TELL1+2
        LDA     #1
        STA     LOCK
        LDX     #0
        JSR     TELLS1          ; (no reverse)
TELL1:  LDA     $FFFF
        BEQ     TELL8
        INC     TELL1+1
        BNE     TELL2
        INC     TELL1+2
TELL2:  CMP     #$80
        BCC     TELL3
        PHA
        LDA     #27
        JSR     SEND
        LDA     #'['
        JSR     SEND
        PLA
        AND     #$0F
        ORA     #'0'
        JSR     SEND
        LDX     #T_COL-T_PLAIN
        JSR     TELLS1
        BRA     TELL1
TELL3:  JSR     SEND
        BRA     TELL1
TELL8:  LDA     #$FF            ; nobody knows now where the cursor is
        STA     CURLN
        STZ     REVON
        STZ     LOCK
        RTS
TELLS1: LDA     T_PLAIN,X
        BEQ     TELL9
        JSR     SEND
        INX
        BNE     TELLS1
; ---- SEND: A goes to the terminal, behind what waits already. It keeps X
SEND:   LDY     RH
        STA     RING,Y
SEND1:  LDA     RH              ; is there room behind it? If not, a tick takes some away
        SEC
        SBC     RT
        CMP     #250
        BCC     SEND2
        DB      TICK
        JMP     SEND1
SEND2:  INC     RH
TELL9:  RTS

T_PLAIN: DB     27,'[m',0
T_COL:  DB      ';46H',0
T_GONE: DB      $82,27,'[K',0
T_QUIET: DB     $82,27,'[=0u',0
T_AWAY: DB      $82,27,'[K',$83,27,'[K',$84,27,'[K',$85,27,'[K',$86,27,'[K',$87,27,'[K',$88,27,'[K',0
T_BAD:  DB      $89,'No instruction: ',0
T_HELP: DB      $82,'Ctrl-C, Esc  STOP'
        DB      $83,'a capital    SHIFT with the letter'
        DB      $84,'^G and a key SHIFT with that one'
        DB      $85,'^R  ^O       RVS, and OFF'
        DB      $86,'Home  End    HOME, CLR    Insert  INST'
        DB      $87,'|  _         pi, left arrow'
        DB      $88,'Tab  other signs   ^L  no capitals',0
T_SET0: DB      $89,27,'%@Signs: a Picoterm',$27,'s ',0  ; (ESC % G and ESC % @ tell a terminal that UTF-8 comes now, and that it is over)
T_SET1: DB      $89,27,'%GSigns: UTF-8      ',0
T_SET2: DB      $89,27,'%@Signs: an IBM PC',$27,'s ',0
T_SET3: DB      $89,27,'%@Signs: plain      ',0
SETLO:  DB      <T_SET0,<T_SET1,<T_SET2,<T_SET3
SETHI:  DB      >T_SET0,>T_SET1,>T_SET2,>T_SET3

; ---- A code that is no instruction: say which and where, and go to READY.
BADCODE: SEI
        CLD
        LDX     #$FA
        TXS
        LDA     BADAT
        STA     BADC1+1
        LDA     BADAT+1
        STA     BADC1+2
BADC1:  LDA     $FFFF
        PHA
        LDX     #<T_BAD
        LDY     #>T_BAD
        JSR     TELL
        INC     LOCK
        LDA     BADAT+1
        JSR     HEX
        LDA     BADAT
        JSR     HEX
        LDA     #' '
        JSR     SEND
        PLA
        JSR     HEX
        STZ     LOCK
        JMP     READY
HEX:    PHA
        LSR     A
        LSR     A
        LSR     A
        LSR     A
        JSR     HEX1
        PLA
        AND     #15
HEX1:   CMP     #10
        BCC     HEX2
        ADC     #6
HEX2:   ADC     #'0'
        JMP     SEND

; ---- READY: the PET goes back to its prompt, with its program as it was: what the key RESTORE was to later ones
READY:  CLD
        LDX     #$FA
        TXS
        STZ     PKEYS
        STZ     $9F             ; no reverse, no quotes, nothing inserted, and no file but the keys and the screen
        STZ     $CD
        STZ     $DC
        STZ     $AC
        JSR     $FFCC
        LDA     #$3D
        STA     PIAFLAG
        CLI
        JMP     (PNMI)

; ============================================================
;  The disk drive: device 8 is the folder PET on the card
;
;  A PET's drive was a computer of its own, at the end of eight wires. The PET sends it names, commands and bytes, and takes bytes back, and its
;  ROM has a routine for each thing that the wires can do. They are replaced by the eight here, so LOAD, SAVE, OPEN and all the others are
;  the ROM's own. What the PET says for OPEN 2,8,2,"NAME,S,R": LISTEN. $F0 + 2. The name, byte by byte. UNLISTEN: now the file is opened.
;  To read: TALK, $60 + 2, bytes, UNTALK. To write: LISTEN, $60 + 2, bytes, UNLISTEN. To close: LISTEN, $E0 + 2, UNLISTEN.
;  The low four bits are the channel: 0 is LOAD's, 1 SAVE's, 15 is for commands, and what it says there is how the last thing went.
;
;  Robb Bates's PET for his B8SIC does it in this way, and he found where the ROM's eight are.
;
;  A file NAME of the type PRG is NAME.PRG on the card, and has in it what it had on a PET's disk: two bytes for where it goes, and the program.
;  SEQ and USR are the other types. Names have up to 8 letters and digits, and what does not fit is left out.
; ============================================================

; ---- All eight keep A, X and Y, and turn the carry off. ENTER puts them away. The way out is LEAVE
LISTEN: JSR     ENTER
        LDA     #1              ; ROLE: 1, the drive listens. 2, it talks. 0, it is not for us
        BNE     TALK1
TALK:   JSR     ENTER
        LDA     #2
TALK1:  STA     ROLE
        LDA     PDEV
        AND     #$1F
        CMP     #8
        BEQ     LEAVE
        STZ     ROLE
        LDA     #$80            ; another device: nobody there
ORST:   ORA     PST
        STA     PST
LEAVE:  LDY     KEEPY
        LDX     KEEPX
        LDA     KEEPA
        CLC
        RTS
TALK2:  JMP     LEAVE
ENTER:  STA     KEEPA
        STX     KEEPX
        STY     KEEPY
        RTS

; ---- the channel, and what it is for
SECOND: JSR     ENTER
        LDX     ROLE
        DEX
        BNE     TALK2
        STA     SEC
        LDX     #$FF
        STX     CHAN
        CMP     #$6F            ; a command follows,
        BEQ     SECON1
        AND     #$F0
        CMP     #$F0            ;   or a name,
        BEQ     SECON1
        PHA
        JSR     FINDCH
        PLA
        CMP     #$E0
        BNE     TALK2
        LDX     CHAN            ;   or this was CLOSE
        BMI     TALK2
        JSR     CLOSE
        JMP     LEAVE
SECON1: STZ     NLEN
        JMP     LEAVE
TKSA:   JSR     ENTER
        LDX     ROLE
        CPX     #2
        BNE     TALK2
        STA     SEC
        JSR     FINDCH
        JMP     LEAVE

; ---- a byte for the drive
CIOUT:  JSR     ENTER
        LDX     ROLE
        DEX
        BNE     CIOUT2
        LDA     SEC
        CMP     #$6F
        BEQ     CIOUT3
        CMP     #$F0
        BCS     CIOUT3
        LDX     CHAN
        BMI     CIOUT2
        LDA     CMODE,X
        CMP     #2
        BNE     CIOUT2
        LDA     KEEPA
        JSR     PUTB
        JMP     LEAVE
CIOUT2: LDA     #$02            ; nobody takes it
        JMP     ORST
CIOUT3: LDY     NLEN
        CPY     #63
        BCS     CIOUT4
        LDA     KEEPA
        STA     NBUF,Y
        INC     NLEN
CIOUT4: JMP     LEAVE

UNLSN:  JSR     ENTER
        LDX     ROLE
        DEX
        BNE     UNTAL1
        LDY     NLEN            ; is there a name, or a command?
        BEQ     UNTAL1
        LDA     #0
        STA     NBUF,Y
        LDA     SEC
        AND     #$0F
        CMP     #$0F
        BNE     UNLSN1
        JSR     COMMAND
        JMP     UNTAL1
UNLSN1: LDA     SEC
        CMP     #$F0
        BCC     UNTAL1
        JSR     OPEN
UNTAL1: STZ     ROLE
        STZ     NLEN
        JMP     LEAVE
UNTALK: JSR     ENTER
        JMP     UNTAL1

; ---- a byte from the drive, in A. With the last one ST is 64
ACPTR:  JSR     ENTER
        LDX     ROLE
        CPX     #2
        BNE     ACPTR2
        LDA     SEC
        AND     #$0F
        CMP     #$0F
        BEQ     ACPTR3
        LDX     CHAN
        BMI     ACPTR2
        JSR     GETB
        BCC     ACPTR9
ACPTR2: LDA     #$02            ; nothing comes
        JSR     ORST
        LDA     #13
ACPTR9: STA     KEEPA
        JSR     LEAVE
        ORA     #0              ; (Z and N are for what came)
        RTS
ACPTR3: LDX     STPOS           ; how the last thing went
        LDA     STTEXT,X
        BEQ     ACPTR4
        INC     STPOS
        BNE     ACPTR9
ACPTR4: LDA     #0              ; read to its end: it is 00 again
        JSR     SAYOK
        LDA     #$40
        JSR     ORST
        LDA     #13
        BNE     ACPTR9

; ---- FINDCH: CHAN = the channel with the number in SEC, or $FF
FINDCH: LDA     SEC
        AND     #$0F
FINDC0: LDX     #NCH-1
FINDC1: CMP     CSEC,X
        BEQ     FINDC2
        DEX
        BPL     FINDC1
FINDC2: STX     CHAN
        RTS

; ============================================================
;  A channel. X says which
; ============================================================

; ---- GETB: A = the next byte. The carry is on if there is none
GETB:   LDA     CMODE,X
        LSR     A
        BCC     GETB8           ; (1 is a file that is read, and 3 the directory)
        JSR     LEFT
        BEQ     GETB8
        LDA     CPOSH,X
        CLC
        ADC     CPAGE,X
        STA     GETB1+2
        LDY     CPOSL,X
GETB1:  LDA     BUFS,Y
        PHA
        JSR     STEPON
        LDA     CLEFT0,X
        BNE     GETB3
        LDA     CLEFT1,X
        BNE     GETB2
        DEC     CLEFT2,X
GETB2:  DEC     CLEFT1,X
GETB3:  DEC     CLEFT0,X
        JSR     LEFT
        BNE     GETB4
        LDA     CMODE,X
        CMP     #3
        BNE     GETB5
        JSR     DIRMORE         ; the directory's next part
        JSR     LEFT
        BNE     GETB6
GETB5:  LDA     #$40            ; that was the last
        JSR     ORST
        BRA     GETB6
GETB4:  LDA     CPOSH,X
        CMP     #2
        BNE     GETB6
        JSR     FILL
GETB6:  PLA
        CLC
        RTS
GETB8:  SEC
        RTS
LEFT:   LDA     CLEFT0,X
        ORA     CLEFT1,X
        ORA     CLEFT2,X
        RTS
STEPON: INC     CPOSL,X
        BNE     STEPO1
        INC     CPOSH,X
STEPO1: RTS

; ---- FILL: the next sector of a file comes into its channel's buffer
FILL:   STX     CHAN
        STZ     CPOSL,X
        STZ     CPOSH,X
        LDA     CPAGE,X
        TAY
        LDA     CFILE,X
        PHA
        LDA     CSECT,X
        INC     CSECT,X
        TAX
        PLA
        JSR     RDSEC
        LDX     CHAN
        RTS
; ---- RDSEC: the sector A (high) X (low) goes to page Y and the next
RDSEC:  STY     RDSEC1+2
        INY
        STY     RDSEC2+2
        DB      READ
        BCS     RDSEC9
        LDX     #0
RDSEC3: DB      GET
RDSEC1: STA     BUFS,X
        INX
        BNE     RDSEC3
        BCS     RDSEC9
RDSEC4: DB      GET
RDSEC2: STA     BUFS,X
        INX
        BNE     RDSEC4
        BCS     RDSEC9
        RTS
RDSEC9: LDX     CHAN            ; no card, or it does not answer: nothing more goes through this channel
        BMI     RDSECA
        LDA     #4
        STA     CMODE,X
RDSECA: LDA     #74
        JMP     SAYERR
WRSEC:  STY     WRSEC1+2
        INY
        STY     WRSEC2+2
        DB      WRITE
        BCS     RDSEC9
        LDX     #0
WRSEC1: LDA     BUFS,X
        DB      PUT
        INX
        BNE     WRSEC1
        BCS     RDSEC9
WRSEC2: LDA     BUFS,X
        DB      PUT
        INX
        BNE     WRSEC2
        BCS     RDSEC9
        RTS

; ---- PUTB: A is the next byte of the file
PUTB:   INC     CLEFT0,X        ; (CLEFT is how long it is, here)
        BNE     PUTB0
        INC     CLEFT1,X
        BNE     PUTB0
        INC     CLEFT2,X
PUTB0:  PHA
        LDA     CPOSH,X
        CLC
        ADC     CPAGE,X
        STA     PUTB1+2
        LDY     CPOSL,X
        PLA
PUTB1:  STA     BUFS,Y
        JSR     STEPON
        LDA     CPOSH,X
        CMP     #2
        BNE     PUTB9
; ---- FLUSH: the buffer goes to the card
FLUSH:  STX     CHAN
        STZ     CPOSL,X
        STZ     CPOSH,X
        LDA     CPAGE,X
        TAY
        LDA     CFILE,X
        PHA
        LDA     CSECT,X
        INC     CSECT,X
        BNE     FLUSH1
        PLA                     ; its 128K are full
        LDA     #4
        STA     CMODE,X
        LDA     #72
        JMP     SAYERR
FLUSH1: TAX
        PLA
        JSR     WRSEC
        LDX     CHAN
PUTB9:  RTS

; ---- CLOSE: a file that was written gets its entry in the directory now
CLOSE:  LDA     CMODE,X
        CMP     #2
        BNE     CLOSE9
        LDA     #0              ; a 0 follows the last byte of every file here, and is not counted
        JSR     PUTB0
        JSR     LASTFL
        LDA     CMODE,X         ; (is all of it on the card?)
        CMP     #2
        BNE     CLOSE9
        LDA     CFILE,X
        JSR     RDENT           ; its entry, in DIRB at Y
        LDX     CHAN
        LDA     CNAMES,X
        TAX
CLOSE1: LDA     CNAME,X
        STA     DIRB,Y
        INX
        INY
        TYA
        AND     #15
        CMP     #13
        BNE     CLOSE1
        LDX     CHAN
        LDA     CLEFT0,X
        STA     DIRB,Y
        LDA     CLEFT1,X
        STA     DIRB+1,Y
        LDA     CLEFT2,X
        STA     DIRB+2,Y
        JSR     WRENT
        LDX     CHAN
CLOSE9: STZ     CMODE,X
        LDA     #$FF
        STA     CSEC,X
        RTS
LASTFL: LDA     CPOSL,X         ; what is in the buffer still
        ORA     CPOSH,X
        BEQ     LASTF1
        JMP     FLUSH
LASTF1: RTS

; ============================================================
;  The directory: 16 sectors of 16 entries, in the first half of each. An entry is a name of up to 12 characters, a 0, and three bytes of
;  length. Entry n is file n, whose 256 sectors begin at 256 n. Entry 0 is the folder's mark. docs/sd-card.md
; ============================================================

; ---- RDENT: the sector with the entry of file A comes to DIRB, and Y is where in it the entry is
RDENT:  PHA
        LSR     A
        LSR     A
        LSR     A
        LSR     A
        JSR     RDDIR
        PLA
        ASL     A
        ASL     A
        ASL     A
        ASL     A
        TAY
        RTS
; ---- RDDIR: sector A of the directory comes to DIRB. WRENT: it goes back
RDDIR:  STA     DSECT
        TAX
        LDA     #0
        DB      READ
        BCS     RDDIR9
        LDX     #0
RDDIR1: DB      GET
        STA     DIRB,X
        INX
        BNE     RDDIR1
        BCS     RDDIR9
RDDIR2: DB      DONE
        RTS
RDDIR9: JMP     RDSEC9
WRENT:  LDX     DSECT
        LDA     #0
        DB      WRITE
        BCS     RDDIR9
        LDX     #0
WRENT1: LDA     DIRB,X
        DB      PUT
        INX
        BNE     WRENT1
        BCS     RDDIR9
        DB      DONE            ; (the other half is filled up with zeros)
        BCS     RDDIR9
        RTS

; ---- START: the card, and our folder. It may be another card than the last time. If there is none, this does not come back to who called it
START:  DB      CARD
        LDA     #OURS
        DB      FOLDER
        BCC     START9
        LDA     #74
        JMP     SAYERR
START9: LDA     #0
        JMP     SAYOK

; ---- FIRST, and NEXT: the next file. Its entry is in ENTRY, its number in FNUM, and the carry is off. If there are no more it is on.
;      FREE is the first number that is free
FIRST:  STZ     FNUM
        STZ     FREE
        LDA     #0
        JSR     RDDIR
NEXT:   INC     FNUM
        LDA     FNUM
        BEQ     NEXT9
        AND     #15
        BNE     NEXT1
        LDA     FNUM
        LSR     A
        LSR     A
        LSR     A
        LSR     A
        JSR     RDDIR
NEXT1:  LDA     FNUM
        ASL     A
        ASL     A
        ASL     A
        ASL     A
        TAX
        LDA     DIRB,X
        BNE     NEXT4
        LDA     FREE            ; a free one, if no channel is writing there just now
        BNE     NEXT
        LDA     FNUM
        LDY     #NCH-1
NEXT3:  CMP     CFILE,Y
        BNE     NEXT5
        LDX     CMODE,Y
        CPX     #2
        BEQ     NEXT
NEXT5:  DEY
        BPL     NEXT3
        STA     FREE
        BRA     NEXT
NEXT4:  LDY     #0
NEXT6:  LDA     DIRB,X
        STA     ENTRY,Y
        INX
        INY
        CPY     #16
        BNE     NEXT6
        CLC
        RTS
NEXT9:  SEC
        RTS

; ---- FIND the first file that NAME and WANT mean. The carry is off if there is one
FIND:   JSR     FIRST
FIND1:  BCS     FIND9
        JSR     MATCH
        BCC     FIND9
        JSR     NEXT
        BRA     FIND1
; ---- MATCH: is the file in ENTRY one that NAME and WANT mean? The carry is off if so, and KIND is its type
MATCH:  LDY     #0              ; where is the point?
MATCH1: LDA     ENTRY,Y
        BEQ     MATCH9          ; none: it is not a PET's
        INY
        CMP     #'.'
        BNE     MATCH1
        LDX     #2              ; behind it is its type: the first letter of it will do,
MATCH2: LDA     ENTRY,Y
        CMP     TYPE1,X
        BNE     MATCH3
        LDA     ENTRY+1,Y       ;   and the second. (A .PAS, say, is none of them)
        CMP     TYPE2,X
        BEQ     MATCH4
MATCH3: DEX
        BPL     MATCH2
        BMI     MATCH9
MATCH4: INX
        STX     KIND
        LDA     WANT            ; 0: any will do
        BEQ     MATCH5
        CMP     KIND
        BNE     MATCH9
MATCH5: LDX     #$FF
MATCH6: INX
        LDA     NAME,X
        BEQ     MATCH7
        CMP     #'*'            ; * is for all that follows,
        BEQ     MATCH8
        CMP     #'?'            ;   and ? for one of any kind
        BNE     MATCH0
        LDA     ENTRY,X
        CMP     #'.'
        BNE     MATCH6
        BEQ     MATCH9
MATCH0: CMP     ENTRY,X
        BEQ     MATCH6
MATCH9: SEC
FIND9:  RTS
MATCH7: LDA     ENTRY,X
        CMP     #'.'
        BNE     MATCH9
MATCH8: CLC
        RTS
TYPE1:  DB      'PSU'
TYPE2:  DB      'RES'
TYPE3:  DB      'GQR'

; ---- PARSE: a name out of NBUF, from PP on: "0:NAME,S,W". NAME gets its letters and digits, 8 of them at most, a 0 follows. WILD is not 0
;      if there is a * or a ? in it. And MAKENM makes a file's name of it
PARSE:  STZ     WILD
        LDX     PP              ; what is before a : is the number of the drive
PARSE1: LDA     NBUF,X
        BEQ     PARSE2
        CMP     #','
        BEQ     PARSE2
        CMP     #'='
        BEQ     PARSE2
        INX
        CMP     #':'
        BNE     PARSE1
        STX     PP
PARSE2: LDY     #0
PARSE3: LDX     PP
        LDA     NBUF,X
        BEQ     PARSE8
        CMP     #','
        BEQ     PARSE8
        CMP     #'='
        BEQ     PARSE8
        INC     PP
        CMP     #'*'
        BEQ     PARSE4
        CMP     #'?'
        BEQ     PARSE4
        CMP     #'-'
        BEQ     PARSE5
        CMP     #'0'
        BCC     PARSE3
        CMP     #'9'+1
        BCC     PARSE5
        AND     #$7F            ; (a letter with SHIFT is the letter)
        CMP     #'A'
        BCC     PARSE3
        CMP     #'Z'+1
        BCS     PARSE3
        BCC     PARSE5
PARSE4: INC     WILD
PARSE5: CPY     #8
        BCS     PARSE3
        STA     NAME,Y
        INY
        BNE     PARSE3
PARSE8: LDA     #0
        STA     NAME,Y
        TYA                     ; (Z: no name at all)
        RTS
MAKENM: LDY     #0              ; NAME and the type WANT: at ENTRY
MAKEN1: LDA     NAME,Y
        BEQ     MAKEN2
        STA     ENTRY,Y
        INY
        BNE     MAKEN1
MAKEN2: LDX     WANT
        LDA     #'.'
        STA     ENTRY,Y
        LDA     TYPE1-1,X
        STA     ENTRY+1,Y
        LDA     TYPE2-1,X
        STA     ENTRY+2,Y
        LDA     TYPE3-1,X
        STA     ENTRY+3,Y
        LDA     #0
        STA     ENTRY+4,Y
        RTS

; ============================================================
;  OPEN: the name is in NBUF, and the channel in SEC
; ============================================================
OPEN:   JSR     FINDCH          ; (was it open? Then that one is closed)
        TXA
        BMI     OPEN1
        JSR     CLOSE
OPEN1:  JSR     START
        BCS     OPEN9
        STZ     PP
        STZ     WANT
        STZ     WAY
        STZ     AGAIN
        LDA     SEC             ; 0 is LOAD, and 1 is SAVE: both want a program
        AND     #$0F
        CMP     #2
        BCS     OPEN2
        STA     WAY
        LDX     #1
        STX     WANT
OPEN2:  LDA     NBUF
        CMP     #'$'
        BEQ     OPENDIR
        CMP     #'@'            ; write over one that is there
        BNE     OPEN3
        INC     AGAIN
        INC     PP
OPEN3:  JSR     PARSE
        BEQ     OPEN33
OPEN4:  LDX     PP              ; ,S and ,W
        LDA     NBUF,X
        BEQ     OPEN7
        INC     PP
        CMP     #','
        BNE     OPEN4
        LDA     NBUF+1,X
        LDY     #2
OPEN5:  CMP     TYPE1,Y
        BNE     OPEN6
        INY
        STY     WANT
        BNE     OPEN4
OPEN6:  DEY
        BPL     OPEN5
        CMP     #'W'
        BNE     OPEN4
        STA     WAY
        BRA     OPEN4
OPEN33: LDA     #33             ; that is no name
        JMP     SAYERR
OPEN9:  RTS
OPEN7:  LDA     WAY
        BNE     OPENWR
; to read
        JSR     FIND
        LDA     #62
        BCS     OPENERR
        JSR     NEWCH
        BCS     OPEN9
        LDA     ENTRY+13
        STA     CLEFT0,X
        LDA     ENTRY+14
        STA     CLEFT1,X
        LDA     ENTRY+15
        STA     CLEFT2,X
        LDA     FNUM
        STA     CFILE,X
        LDA     #1
        STA     CMODE,X
        JMP     FILL
OPENERR: JMP    SAYERR
; the directory
OPENDIR: INC    PP
        JSR     PARSE
        BNE     OPEND1
        LDA     #'*'            ; all of them
        STA     NAME
        STZ     NAME+1
OPEND1: STZ     WANT
        JSR     NEWCH
        BCS     OPEN9
        LDA     #3
        STA     CMODE,X
        STZ     HOWMANY
        JMP     DIRMORE
; to write
OPENWR: LDA     WILD
        BNE     OPEN33
        LDA     WANT
        BNE     OPENW1
        LDA     #2              ; if it does not say what, it is SEQ
        STA     WANT
OPENW1: JSR     FIND
        LDX     FNUM
        BCC     OPENW2
        LDX     FREE
        LDA     #72
        CPX     #0
        BEQ     OPENERR
        BNE     OPENW3
OPENW2: LDA     AGAIN
        BNE     OPENW3
        LDA     #63
        BNE     OPENERR
OPENW3: STX     FNUM
        JSR     MAKENM
        JSR     NEWCH
        BCS     OPENW9
        LDA     FNUM
        STA     CFILE,X
        LDA     #2
        STA     CMODE,X
        LDY     CNAMES,X
        LDX     #0
OPENW4: LDA     ENTRY,X
        STA     CNAME,Y
        INY
        INX
        CPX     #13
        BNE     OPENW4
OPENW9: RTS
; ---- NEWCH: X and CHAN = a channel for SEC. If all are taken, the carry is on
NEWCH:  LDA     #$FF
        JSR     FINDC0
        LDA     #70
        CPX     #$FF
        BEQ     SAYERR
        LDA     SEC
        AND     #$0F
        STA     CSEC,X
        STZ     CPOSL,X
        STZ     CPOSH,X
        STZ     CSECT,X
        STZ     CLEFT0,X
        STZ     CLEFT1,X
        STZ     CLEFT2,X
        CLC
        RTS

; ============================================================
;  How it went: STTEXT is what channel 15 says, "62, FILE NOT FOUND,00,00"
; ============================================================
; ---- SAYERR: error A. The carry is on afterwards
SAYERR: JSR     SAYOK
        SEC
        RTS
SAYOK:  STZ     COUNT
SAYST:  STA     ERRNO
        STZ     STPOS
        LDX     #0
        JSR     DECIM
        LDA     #','
        JSR     SAYS
        LDA     #' '
        JSR     SAYS
        LDY     #0              ; find its words
SAYS1:  LDA     WORDS,Y
        BEQ     SAYS3           ; (the last one: 0)
        CMP     ERRNO
        BEQ     SAYS3
SAYS2:  INY
        LDA     WORDS,Y
        BPL     SAYS2
        INY
        BNE     SAYS1
SAYS3:  INY
        LDA     WORDS,Y
        PHP
        AND     #$7F
        JSR     SAYS
        PLP
        BPL     SAYS3
        LDA     #','
        JSR     SAYS
        LDA     COUNT
        JSR     DECIM
        LDA     #','
        JSR     SAYS
        LDA     #0
        JSR     DECIM
        LDA     #0
SAYS:   STA     STTEXT,X
        INX
        CLC
        RTS
DECIM:  LDY     #'0'-1          ; A as two digits
        SEC
DECIM1: INY
        SBC     #10
        BCS     DECIM1
        ADC     #'0'+10
        PHA
        TYA
        JSR     SAYS
        PLA
        BRA     SAYS
WORDS:  DB      1,'FILES SCRATCHE','D'+128
        DB      30,'SYNTAX ERRO','R'+128
        DB      33,'NO SUCH NAM','E'+128
        DB      62,'FILE NOT FOUN','D'+128
        DB      63,'FILE EXIST','S'+128
        DB      70,'NO CHANNE','L'+128
        DB      72,'DISK FUL','L'+128
        DB      73,'VMH11 SD CAR','D'+128
        DB      74,'DRIVE NOT READ','Y'+128
        DB      0,'O','K'+128
DSTAT:  LDA     ERRNO
        LDX     #<STTEXT
        LDY     #>STTEXT
        RTS

; ============================================================
;  Commands, on channel 15: S0:NAME deletes, R0:NEW=OLD gives a new name, I and V do nothing, for a card does not need it
; ============================================================
COMMAND: LDY    NLEN            ; (a CR at its end is not meant)
        LDA     NBUF-1,Y
        CMP     #13
        BNE     COMM1
        LDA     #0
        STA     NBUF-1,Y
COMM1:  JSR     START
        BCS     COMM9
        STZ     PP
        STZ     WANT
        LDA     NBUF
        CMP     #'I'
        BEQ     COMM9
        CMP     #'V'
        BEQ     COMM9
        CMP     #'S'
        BEQ     SCRATCH
        CMP     #'R'
        BEQ     RENAME
        LDX     #73
        CMP     #'U'
        BEQ     COMM8
        LDX     #30
COMM8:  TXA
        JMP     SAYERR
COMM9:  RTS
NAME33: LDA     #33
        JMP     SAYERR
; ---- a colon has to be there, or else a letter of the command would count as the name
COLON:  LDX     #0
COLON1: LDA     NBUF,X
        BEQ     NAME33
        INX
        CMP     #':'
        BNE     COLON1
        CLC
        RTS
SCRATCH: JSR    COLON
        BCS     COMM9
SCRA0:  JSR     PARSE
        BEQ     SCRA4
        JSR     FIND
SCRA1:  BCS     SCRA4
        LDA     FNUM            ; its first letter goes, and it is free
        ASL     A
        ASL     A
        ASL     A
        ASL     A
        TAX
        STZ     DIRB,X
        JSR     WRENT
        INC     COUNT
SCRA2:  JSR     NEXT
        BCS     SCRA4
        JSR     MATCH
        BCS     SCRA2
        BCC     SCRA1
SCRA4:  LDX     PP              ; another one behind a comma?
        LDA     NBUF,X
        CMP     #','
        BNE     SCRA5
        INC     PP
        BRA     SCRA0
SCRA5:  LDA     #1
        JMP     SAYST
RENAME: JSR     COLON
        BCS     COMM9
        JSR     PARSE
        BEQ     NAME33
        LDA     WILD
        BNE     NAME33
        LDX     #8
RENAM1: LDA     NAME,X
        STA     NEWNAME,X
        DEX
        BPL     RENAM1
        INC     PP              ; (the =)
        JSR     PARSE
        BEQ     NAME33
        JSR     FIND
        LDA     #62
        BCS     COMM8A
        LDA     KIND
        STA     WANT
        LDA     FNUM
        STA     OLDNUM
        LDX     #8
RENAM2: LDA     NEWNAME,X
        STA     NAME,X
        DEX
        BPL     RENAM2
        JSR     FIND
        BCC     RENAM8          ; (it is there already)
        LDA     OLDNUM
        JSR     RDENT
        STY     PP
        JSR     MAKENM
        LDX     PP
        LDY     #0
RENAM3: LDA     ENTRY,Y
        STA     DIRB,X
        INX
        INY
        CPY     #13
        BNE     RENAM3
        JMP     WRENT
RENAM8: LDA     #63
COMM8A: JMP     SAYERR

; ============================================================
;  The directory as a program, for LOAD"$",8 and LIST: a line for each file, and the line's number is how many blocks of 254 bytes it has
; ============================================================
; ---- DIRMORE: the next part of it, a sector's worth, comes into the channel's buffer. Every line has 32 bytes
DIRMORE: STX    CHAN
        STZ     CPOSL,X
        STZ     CPOSH,X
        STZ     CLEFT0,X
        STZ     CLEFT1,X
        STZ     PUTL1+1
        LDA     CPAGE,X
        STA     PUTL1+2
        LDA     CSECT,X
        CMP     #17
        BCS     DIRM9           ; that was all
        CMP     #16
        BEQ     DIRMEND
        INC     CSECT,X
        JSR     RDDIR
        LDA     DSECT
        BNE     DIRM1
        LDY     #0              ; the first line: the disk's name
DIRM0:  LDA     HEADER,Y
        JSR     PUTL
        INY
        CPY     #32
        BNE     DIRM0
DIRM1:  LDA     #0              ; (the folder's mark is no file: it has no point in it)
DIRM2:  PHA
        TAX
        LDA     DIRB,X
        BEQ     DIRM4
        LDY     #0
DIRM3:  LDA     DIRB,X
        STA     ENTRY,Y
        INX
        INY
        CPY     #16
        BNE     DIRM3
        INC     HOWMANY
        JSR     MATCH
        BCS     DIRM4
        JSR     DIRLINE
DIRM4:  PLA
        CLC
        ADC     #16
        BNE     DIRM2
        LDX     CHAN
        LDA     PUTL1+1         ; nothing in this sector? Then on to the next
        STA     CLEFT0,X
        LDA     PUTL1+2
        SEC
        SBC     CPAGE,X
        STA     CLEFT1,X
        ORA     CLEFT0,X
        BEQ     DIRMORE
DIRM9:  RTS
DIRMEND: INC    CSECT,X         ; the last line: how many more files there is room for
        LDA     #1
        JSR     PUTL
        JSR     PUTL
        LDA     HOWMANY         ; (the mark counts, and so this is 255 less the files)
        EOR     #$FF
        INC     A
        JSR     PUTL
        LDY     #0
DIRM5:  LDA     TRAILER,Y
        JSR     PUTL
        INY
        CPY     #TRAILN
        BNE     DIRM5
        LDX     CHAN
        LDA     PUTL1+1
        STA     CLEFT0,X
        RTS
PUTL:
PUTL1:  STA     BUFS
        INC     PUTL1+1
        BNE     PUTL2
        INC     PUTL1+2
PUTL2:  RTS
HEADER: DB      $01,$04,1,1,0,0,$12,'"VMH11 SD CARD   " SD 2A',0
TRAILER: DB     0,'FILES FREE.',0,0,0
TRAILN  EQU     *-TRAILER

; ---- DIRLINE: a line for the file in ENTRY
DIRLINE: LDA    #1
        JSR     PUTL
        JSR     PUTL
        LDA     ENTRY+13        ; its blocks: 254 away from its length, as often as it goes
        STZ     NUM
        STZ     NUM1
DIRL1:  INC     NUM
        BNE     DIRL2
        INC     NUM1
DIRL2:  LDA     ENTRY+13
        SEC
        SBC     #254
        STA     ENTRY+13
        LDA     ENTRY+14
        SBC     #0
        STA     ENTRY+14
        LDA     ENTRY+15
        SBC     #0
        STA     ENTRY+15
        BCC     DIRL3
        LDA     ENTRY+13
        ORA     ENTRY+14
        ORA     ENTRY+15
        BNE     DIRL1
DIRL3:  LDA     NUM
        JSR     PUTL
        LDA     NUM1
        JSR     PUTL
        LDY     #3              ; the names stand in a column, whatever the number
        LDA     NUM1
        BNE     DIRL4
        LDA     NUM
        CMP     #100
        BCS     DIRL4
        INY
        CMP     #10
        BCS     DIRL4
        INY
DIRL4:  STY     COUNT
        LDA     #' '
DIRL5:  JSR     PUTL
        DEY
        CPY     #2
        BNE     DIRL5
        LDA     #'"'
        JSR     PUTL
        LDY     #0
DIRL6:  LDA     ENTRY,Y
        INY
        CMP     #'.'
        BEQ     DIRL7
        JSR     PUTL
        BRA     DIRL6
DIRL7:  LDA     #'"'
        JSR     PUTL
        LDA     #' '
DIRL8:  JSR     PUTL
        INY
        CPY     #20
        BNE     DIRL8
        LDX     KIND
        LDA     TYPE1-1,X
        JSR     PUTL
        LDA     TYPE2-1,X
        JSR     PUTL
        LDA     TYPE3-1,X
        JSR     PUTL
        LDY     COUNT           ; and spaces and a 0, so that it is 32 bytes
        LDA     #' '
DIRL9:  CPY     #5
        BEQ     DIRL10
        JSR     PUTL
        INY
        BRA     DIRL9
DIRL10: STZ     COUNT
        LDA     #0
        JMP     PUTL

; ============================================================
;  The cells of all this
; ============================================================
SPOIL:  DB      0               ; the line that HOOK spoils next
PART:   DB      0
PARTS   EQU     128             ; how much longer than 32 ticks it is from one interrupt to the next, in 256ths of a tick
CHARS:  DB      $FF             ; bit 1 of VIACHAR as it was
SET:    DB      0               ; the terminal's signs, 0 to 3
WAITING: DB     0
HELD:   DB      0               ; the key that is down
HOLD:   DB      0               ;   for how much longer,
AGE:    DB      0               ;   and for how long it has been
GAP:    DB      0
PEND:   DB      0               ; the key that waits to be pressed
TELLS:  DB      0               ; not 0: this terminal says when a key is let go
ESCN:   DB      0
ESCT:   DB      0
NUM:    DB      0
NUM1:   DB      0
SEP:    DB      0
SHIFTED: DB     0
CAPS:   DB      0
TOLD:   DB      0
HOWWAIT: DB     0
HELP:   DB      0
ROLE:   DB      0
SEC:    DB      0
CHAN:   DB      $FF
KEEPA:  DB      0
KEEPX:  DB      0
KEEPY:  DB      0
CSEC:   DB      $FF,$FF,$FF     ; a channel's number, $FF if it is free
CMODE:  DB      0,0,0           ; 1: a file is read, 2: written. 3: the directory. 4: it went wrong
CFILE:  DB      0,0,0           ; the file's number on the card,
CSECT:  DB      0,0,0           ;   and the sector of it that comes next
CPAGE:  DB      >BUFS,>BUFS+2,>BUFS+4
CPOSL:  DB      0,0,0           ; the place in the buffer
CPOSH:  DB      0,0,0
CLEFT0: DB      0,0,0           ; how many bytes are left to read, or have been written
CLEFT1: DB      0,0,0
CLEFT2: DB      0,0,0
CNAMES: DB      0,13,26
CNAME:  DS      39
NBUF:   DS      64              ; a name or a command as the PET sends it
NLEN:   DB      0
PP:     DB      0
NAME:   DS      9
NEWNAME: DS     9
WILD:   DB      0
WANT:   DB      0               ; the type: 1 PRG, 2 SEQ, 3 USR
KIND:   DB      0
WAY:    DB      0
AGAIN:  DB      0
ENTRY:  DS      16
FNUM:   DB      0
FREE:   DB      0
OLDNUM: DB      0
DSECT:  DB      0
HOWMANY: DB     0
COUNT:  DB      0
ERRNO:  DB      73
STPOS:  DB      0
STTEXT: DB      '73, VMH11 SD CARD,00,00',0
        DS      12
WHICH:  DB      0
PAGES:  DB      0
ALLAA:  DB      0
; ============================================================
;  The start
; ============================================================
BOOT:   LDX     #$FF            ; the ROM has read this from the card, and LOCK is on: nobody looks at the screen yet
        TXS
        LDX     #T_START-TEXTS2 ; letters of all 256 codes, for a Picoterm, no cursor, and tell us when a key is let go
        JSR     TYPES
        JSR     ROWS
        LDA     #0              ; the chips. Nothing is asked of them, so nearly all is 0
        TAX
BOOT1:  STA     $E800,X
        INX
        BNE     BOOT1
        DEX
        STX     $E840           ; (the wires of a bus that nobody pulls down)
        JSR     LETGO
        STZ     GAP
        LDA     #$FF
        STA     CURLN
        STZ     REVON
        STZ     VTOP
        STA     CHARS           ; (neither of the two: so HOOK makes the signs)
        LDA     WARM            ; is there a PET's program in the memory? Then back to it
        BEQ     COLD
        LDA     #$0C
        STA     VIACHAR
        LDA     SAVEV           ; its ROM has never said where its interrupts go: then it has not come far
        BEQ     COLD
        LDX     #5              ; a program that was stopped may have had its own
BOOT2:  LDA     SAVEV,X
        STA     $90,X
        DEX
        BPL     BOOT2           ; (LOCK stays on: the first interrupt makes the signs, and then it is off)
        INC     TOLD
        JMP     READY
COLD:   STZ     SIG2            ; not before the first key is there something to be kept
        STZ     SAVEV
        JSR     PETROMS
        LDA     #255            ; (what is typed now is for the first line)
        STA     WAITING
        SEI
        JMP     ($FFFC)

; ---- ROWS: how many lines has the terminal? It is sent to the last there could be, and asked where it is. What does not answer has 24.
;      KTL is set so that the ROM thinks it has too many keys, and leaves what comes to us
ROWS:   LDA     #1
        STA     KTL
        LDA     #24
        STA     VROWS
        LDX     #T_WHERE-TEXTS2
        JSR     TYPES
        STZ     NUM
        LDY     #0              ; 400 ticks, a fifth of a second
        LDX     #2
ROWS1:  LDA     ULINE
        LSR     A
        BCC     ROWS2
        LDA     UDATA
        CMP     #';'            ; ESC [ 25 ; 80 R
        BEQ     ROWS4
        CMP     #'R'
        BEQ     ROWS5
        SEC
        SBC     #'0'
        CMP     #10
        BCS     ROWS1
        PHA
        LDA     NUM
        ASL     A
        ASL     A
        ADC     NUM
        ASL     A
        STA     NUM
        PLA
        ADC     NUM
        STA     NUM
        JMP     ROWS1
ROWS4:  LDA     NUM
        CMP     #25
        BCC     ROWS1
        LDA     #25
        STA     VROWS
        STZ     NUM
        JMP     ROWS1
ROWS2:  DB      TICK
        INY
        CPY     #200
        BNE     ROWS1
        LDY     #0
        DEX
        BNE     ROWS1
ROWS5:  STZ     KTL
        RTS

TYPES:  LDA     TEXTS2,X
        BEQ     TYPES1
        DB      TYPE
        INX
        BNE     TYPES
TYPES1: RTS
TEXTS2  EQU     *
T_START: DB     27,'F',27,'[?25l',27,'[=2u',0
T_WHERE: DB     27,'[999;1H',27,'[6n',0
T_NOROM: DB     27,'[10;5HThere is no PETOURS.ROM in the card',$27,'s folder PET',0

; ---- PETROMS: Commodore's ROMs, if all of them are there, and the right ones. If not, ours
PETROMS: DB     CARD
        LDA     #OURS
        DB      FOLDER
        LDX     #0
PETR1:  STX     WHICH
        JSR     LOADROM
        BCS     PETOURS
        LDX     WHICH
        INX
        CPX     #5
        BNE     PETR1
; They are in. Is it the set that we know the places in? At $E0BF it waits for a key, and page $FE is all $AA
        LDX     #5
PETR2:  LDA     $E0BF,X
        CMP     WAITS,X
        BNE     PETOURS
        DEX
        BPL     PETR2
        LDA     ALLAA
        BNE     PETOURS
        LDX     #5
PETR3:  LDA     WAITNEW,X
        STA     $E0BF,X
        DEX
        BPL     PETR3
        LDX     #0              ; and its eight routines for the wires of the drive become JMPs to ours
PETR4:  LDA     WIRES,X
        STA     PETR5+1
        LDA     WIRES+1,X
        STA     PETR5+2
        LDY     #0
PETR6:  LDA     WIRES+2,X
PETR5:  STA     $FFFF,Y
        INX
        INY
        CPY     #3
        BNE     PETR6
        INX
        INX
        CPX     #40
        BNE     PETR4
        LDA     $FFE2           ; BASIC asks for STOP at $FFE1, after each statement, and prints with $FFD2. Both come by here first
        STA     STOPQ+2
        LDA     $FFE3
        STA     STOPQ+3
        LDA     $FFD3
        STA     PRINTQ+2
        LDA     $FFD4
        STA     PRINTQ+3
        LDY     #$E2
        LDA     #<STOPQ
        LDX     #>STOPQ
        JSR     PETR7
        LDY     #$D3
        LDA     #<PRINTQ
        LDX     #>PRINTQ
PETR7:  DB      $83             ; (A to page $FF, at Y)
        TXA
        INY
        DB      $83
        RTS
STOPQ:  DB      PAST
        JMP     $FFFF
PRINTQ: DB      PAST
        JMP     $FFFF
PETOURS: LDX    #5
        STX     WHICH
        JSR     LOADROM
        BCS     PETR9
        RTS
PETR9:  LDX     #T_NOROM-TEXTS2
        JSR     TYPES
PETR10: JMP     PETR10
WAITS:  DB      $A5,PKEYS,$85,PFLASH,$F0,$FA    ; there: LDA PKEYS, STA PFLASH, BEQ back
WAITNEW: DB     $20,<KEYS,>KEYS,$EA,$EA,$EA
WIRES:  DW      $F0D2
        DB      $4C,<TALK,>TALK
        DW      $F0D5
        DB      $4C,<LISTEN,>LISTEN
        DW      $F143
        DB      $4C,<SECOND,>SECOND
        DW      $F193
        DB      $4C,<TKSA,>TKSA
        DW      $F19E
        DB      $4C,<CIOUT,>CIOUT
        DW      $F1AE
        DB      $4C,<UNTALK,>UNTALK
        DW      $F1B9
        DB      $4C,<UNLSN,>UNLSN
        DW      $F1C0
        DB      $4C,<ACPTR,>ACPTR

; ---- LOADROM: the file number WHICH of ROMS comes to its place. The carry is on if it is not there. Page $FE is left out: in Commodore's it is
;      filler, all $AA, and here it is the ROM's cells and the UART. (ALLAA is 0 if so.) Page $FF takes the ROM's call $83
LOADROM: LDA    WHICH
        ASL     A
        ASL     A
        ASL     A
        STA     NUM             ; (8 bytes each)
        JSR     FIRST
LOADR1: BCS     LOADR9
        LDX     NUM
        LDY     #3              ; "PET" is not in the list
LOADR2: LDA     ENTRY,Y
        CMP     #'.'
        BEQ     LOADR3
        CMP     ROMS,X
        BNE     LOADR4
        INX
        INY
        CPY     #9
        BNE     LOADR2
LOADR4: JSR     NEXT
        BRA     LOADR1
LOADR3: LDA     ENTRY+1,Y       ; .ROM, and not .PRG
        CMP     #'R'
        BNE     LOADR4
        LDA     ENTRY+2,Y
        CMP     #'O'
        BNE     LOADR4
        LDX     NUM
        LDA     ROMS+5,X
        STA     LOADR6+2
        LDA     ROMS+6,X
        STA     PAGES
        LDA     FNUM
        LDX     #0
        DB      READ
        BCS     LOADR9
LOADR5: LDY     #0
        LDA     LOADR6+2
        CMP     #$FE
        BEQ     LOADR8
        CMP     #$FF
        BEQ     LOADRF
LOADR7: DB      GET
LOADR6: STA     $FF00,Y
        INY
        BNE     LOADR7
LOADRA: BCS     LOADR9
        INC     LOADR6+2
        DEC     PAGES
        BNE     LOADR5
        DB      DONE
        CLC
LOADR9: RTS
LOADRF: DB      GET
        DB      $83
        INY
        BNE     LOADRF
        BEQ     LOADRA
LOADR8: STZ     ALLAA
LOADRB: DB      GET
        EOR     #$AA
        ORA     ALLAA
        STA     ALLAA
        INY
        BNE     LOADRB
        BEQ     LOADRA
ROMS:   DB      'B000',0,$B0,16,0       ; the name without PET, where it goes, and how many pages
        DB      'C000',0,$C0,16,0
        DB      'D000',0,$D0,16,0
        DB      'E000',0,$E0,8,0
        DB      'F000',0,$F0,16,0
        DB      'OURS',0,$C0,64,0

        IF      * > $B000
        .ERROR  this runs into the PET's ROM
        ENDIF
        DS      $B000-*
