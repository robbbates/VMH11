; ============================================================
;  The card with a second UART and a modem: an ESP32 that runs Zimodem. INCLUDE modem.asm. Only the terminal takes it in today, but nothing in here knows
;  what a terminal is, so that another ROM can have it one day.
;
;  THE CARD. A TL16C550C, the same chip as the computer's own UART, with the same clock, so the same numbers set its speed. The ESP32 takes commands as the modems of
;  1985 did: a line that begins with AT. ATD"host:23" calls a computer on the internet, and from then on every byte goes to it and every byte comes from it.
;
;  Five wires are between the two: what goes out, what comes in, /RTS and /CTS (each of the two can stop the other with its own), and /DCD: the ESP32 holds it low as
;  long as there is a call.
;
;  What the ROM that takes this in must give:
;    cells   MDC, MDT (three, one after the other), MDROOM, MDLIM, MDTRY and MDNUM
;    MDP     a pointer, two cells: a register from $08 to $0E, and the one behind it
;    MDLINE  a page: the line that the modem said last, with a 0 behind it
;    MDWAITS a macro. It is run some hundred times a second while a wait goes on. It may jump to MDRX9 if nobody wants to wait any longer
;    TENTHS  256. A wait of n tenths of a second is TENTHS-n
; ============================================================

; ---- Where the card is. This is the one place that says so.
;      CARDNO: several cards may want the same eight addresses one day. Then each has a number, and hears nothing until that number is in the UART's scratch register.
;      Nothing looks at it yet
CARDNO  = 1
SLOTREG = $FF                   ; (the scratch register of the computer's own UART)
CARDAT  = $F0                   ; its eight registers are cells from here on

MRBR    = CARDAT+0              ; the byte that came, or the one to send
MDLM    = CARDAT+1
MFCR    = CARDAT+2
MLCR    = CARDAT+3
MMCR    = CARDAT+4
MLSR    = CARDAT+5
MMSR    = CARDAT+6              ; bit 7: there is a call
MSCR    = CARDAT+7

; ---- Is the card there? A = 0: yes, and its UART is set up, for 115,200 baud.
;      Its scratch register keeps what is stored in it. With no card, nobody answers: the wires may still hold what was on them last, but not two different bytes
        LOOSE
MDCARD: LDA #CARDNO
        STA SLOTREG
        LDA #$55
        STA MSCR
        LDA MSCR
        XOR #$55
        JNZ MDCAR9
        LDA #$AA
        STA MSCR
        LDA MSCR
        XOR #$AA
        JNZ MDCAR9
        STC MDT,#4,#0
        CALL MDSPED
        LDA #0
MDCAR9: RET MDCARD
; ---- The speed: MDT and the cell behind it say by what the clock is divided. 4 is 115,200 baud, and 384 is 1,200.
;      From here on only our own side of the handshake works: /RTS is low, "send". Whether the modem's own wire can be believed is not known yet: see MDFIND
        LOOSE
MDSPED: LDA #$83                ; (as the computer's own UART is set up)
        STA MLCR
        LDA MDT
        STA MRBR
        LDA MDT+1
        STA MDLM
        LDA #$03
        STA MLCR
        LDA #$87                ; FIFOs on, and both empty. 8 bytes waiting: /RTS says stop, if it works by itself
        STA MFCR
        LDA #$02
        STA MMCR
        STC MDROOM,#0
        RET MDSPED

; ---- Send A. It waits for room, but never for ever: after half a second the byte is dropped.
;      The UART says when its 16 places are all empty, and not how many are. So MDROOM counts how many bytes may still go without asking again
        LOOSE
MDTX:   STA MDC
        LDA MDROOM
        JNZ MDTX3
        STC MDT,#0,#0           ; (65,536 times round, and six times that. Once is 10 steps)
        STI #TENTHS-6
MDTX1:  LDA MLSR
        AND #$20
        JNZ MDTX2
        INC MDT
        JNZ MDTX1
        INC MDT+1
        JNZ MDTX1
        INC MDT+2
        JNZ MDTX1
        RET MDTX
MDTX2:  STC MDROOM,#16
MDTX3:  DEC MDROOM
        LDA MDC
        STA MRBR
        RET MDTX
; ---- Send the text at MDP, up to its 0
        LOOSE
MDSAY:  LDA MDP+
        LMPA
        JZ  MDSAY9
        CALL MDTX
        INC MDP
        JNZ MDSAY
        INC MDP+1
        JMP MDSAY
MDSAY9: RET MDSAY

; ---- The next byte from the modem goes to MDC. It waits MDLIM tenths of a second. A = 0: none came
        LOOSE
MDRX:   LDA MDLIM
        STA MDT+2
MDRX1:  STC MDT,#0,#TENTHS-144  ; (256 times 144 times 20 steps are a tenth of a second)
MDRX2:  LDA MLSR
        AND #1
        JNZ MDRX3
        LDA MLSR                ; (only to make it 20 steps)
        LDA MLSR
        LDA MDC
        INC MDT
        JNZ MDRX2
        MDWAITS
        INC MDT+1
        JNZ MDRX2
        INC MDT+2
        JNZ MDRX1
MDRX9:  LDA #0
        RET MDRX
MDRX3:  LDA MRBR
        STA MDC
        LDA #1
        RET MDRX
; ---- The modem's next line goes to MDLINE, without its end, and empty ones are not counted. A = its first letter, or 0: nothing came in time
        LOOSE
MDREAD: STC MDP,#0
MDREA1: CALL MDRX
        JZ  MDREA9
        LDA MDC
        SUB #32
        JC  MDREA2
        LDA MDC
        LML MDP,#>MDLINE
        STA M+
        LDA MDP                 ; (a line that is longer than a page loses what does not fit)
        XOR #$FF
        JZ  MDREA1
        INC MDP
        JMP MDREA1
MDREA2: LDA MDC                 ; the end of a line is CR LF, so the LF is only an empty line more
        XOR #13
        JNZ MDREA1
        LDA MDP
        JZ  MDREA1
        LML MDP,#>MDLINE
        STI #0
        LML #0,#>MDLINE
        LDA M+
MDREA9: RET MDREAD
; ---- A command: the text at A in page MDTXT, and CR. Then the answer, as in MDREAD. What the modem said before that, and nobody read, is thrown away.
;      CALL MDCMD/MDASK: only the CR and the answer, if the program has sent a line itself. CALL MDCMD/MDNEXT: one more line of an answer.
;      A = its first letter: O for OK, C for CONNECT, E for ERROR and N for NO ANSWER and the like
        LOOSE
MDCMD:  STA MDP
        LDM MDP+1
        STI #>MDTXT
MDCMD1: LDA MRBR                ; (reading an empty one does no harm)
        LDA MLSR
        AND #1
        JNZ MDCMD1
        CALL MDSAY
MDASK:  LDA #13
        CALL MDTX
MDNEXT: CALL MDREAD
        RET MDCMD

; ---- Find the modem, and set it as we need it. A = 0: it does not answer.
;      A new ESP32 may talk at 1,200 baud or at 115,200, so both are tried. What is said to it:
;         E0 Q0 V1 X1  it does not repeat what it is sent, and answers in words
;         F0           it minds our /RTS, and we may mind its /CTS
;         S62=0        it leaves Telnet to us. Its own answers would refuse the other side's echo, and then nobody would echo
;         B115200      the speed. &W keeps it all, and so this is needed only once in a modem's life
;      If a call is on, because only RESET was pressed here, then nothing is said at all: it would go to the other side
        LOOSE
MDFIND: LDA MMSR
        JN  MDFIN8
        STC MDLIM,#TENTHS-5
        CALL MDSETS
        JZ  MDFIN8
        STC MDT,#<384,#>384
        CALL MDSPED
        STC MDLIM,#TENTHS-15
        CALL MDSETS
        JNZ MDFIN9
        LDA #<MDFAST            ; (it answers this one at the old speed, or at the new one, and that nobody has to know)
        CALL MDCMD
        STC MDT,#4,#0
        CALL MDSPED
        LDA #<MDKEEP
        CALL MDCMD
MDFIN8: LDA #$22                ; now each of the two minds the other's wire, and the UART does that by itself
        STA MMCR
        LDA #1
        RET MDFIND
MDFIN9: STC MDT,#4,#0
        CALL MDSPED
        LDA #0
        RET MDFIND
; ---- Say ATE0, and see whether the modem says OK. Twice, for half a line may still lie there, or rubbish that it heard at the other speed: then the first time gives an error.
;      A modem that nobody has told yet sends our own line back before its answer. That is why it is told with a short one: nobody reads here while we send, and the UART holds 16
;      bytes. Then all the rest. A = 0: it is set
        LOOSE
MDSETS: STC MDTRY,#TENTHS-2
MDSET1: LDA #<MDQUIE
        CALL MDCMD
MDSET2: XOR #'O'
        JZ  MDSET9
        XOR #'O'^'E'
        JZ  MDSET3
        XOR #'E'
        JZ  MDSET3
        CALL MDCMD/MDNEXT
        JMP MDSET2
MDSET3: INC MDTRY
        JNZ MDSET1
        LDA #1
        RET MDSETS
MDSET9: LDA #<MDSET
        CALL MDCMD
        LDA #0
        RET MDSETS

; ---- Hang up. +++ with a second of silence before it and behind it is for the modem itself, and not for the other side: it says OK, and the call waits. ATH ends it.
;      A = 0: there is no call any more
        LOOSE
MDHANG: STC MDTRY,#TENTHS-3
MDHAN1: LDA MMSR
        JNN MDHAN9
        STC MDLIM,#TENTHS-11
        STC MDT,#0,#TENTHS-144
        STI #TENTHS-11
MDHAN2: CALL MDRX/MDRX2         ; the silence: nothing from us. What the other side still says is thrown away, and the wait goes on where it was
        JNZ MDHAN2
        LDA #<MDPLUS
        STA MDP
        LDM MDP+1
        STI #>MDTXT
        CALL MDSAY
        LDM MDNUM
        STI #0
MDHAN3: CALL MDREAD             ; its OK may come behind lines of the other side's. (No more than 255 of them, or a talkative one could keep us here)
        JZ  MDHAN4
        XOR #'O'
        JZ  MDHAN4
        INC MDNUM
        JNZ MDHAN3
MDHAN4: LDA #<MDOFF
        CALL MDCMD
        INC MDTRY
        JNZ MDHAN1
        LDA #1
        RET MDHANG
MDHAN9: LDA #0
        RET MDHANG

; ---- what is said to it. MDTEXTS stands where the ROM stores its texts, in page MDTXT
        MACRO MDTEXTS
MDSET   = HERE
        TEXT "ATQ0V1X1F0S62=0\0"
MDQUIE  = HERE
        TEXT "ATE0\0"
MDFAST  = HERE
        TEXT "ATB115200\0"
MDKEEP  = HERE
        TEXT "AT&W\0"
MDPLUS  = HERE
        TEXT "+++\0"
MDOFF   = HERE
        TEXT "ATH\0"
        ENDM
