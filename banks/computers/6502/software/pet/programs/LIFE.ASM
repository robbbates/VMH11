; LIFE for a Commodore PET: Conway's game on the whole screen, in 6502 machine code. LOAD"LIFE",8 and RUN: line 10 is
; SYS1037, the code after it. Space starts afresh, STOP ends.
;
; Each of the screen's 1,000 characters is a cell: a filled circle lives. A cell with 3 neighbours lives next, one with 2
; stays as it is, any other is empty. The neighbours are counted from the living side: every living cell adds 1 to the 8
; counts around it, so the empty places, most of a screen, cost next to nothing.
;
; The counts are a byte a cell, in the screen's order, 40 to a row, with a row more at each end. The cell i of the screen
; has its own count at CNT + 41 + i, and its neighbours' at CNT + i and 1, 2, 40, 42, 80, 81, 82 on. So a row's right edge
; meets the next row's left edge. An index register reaches 256 bytes, so each loop is in four parts of 250 cells.
SCR     = $8000
CNT     = $1000                 ; past this program, in RAM that BASIC does not use while it runs
LIVE    = 81                    ; the screen's code of a filled circle
GETIN   = $FFE4                 ; the kernal's: a key from the keyboard's buffer, or 0
T1      = $E844                 ; the VIA's timer 1, which counts all the time
rnd     = $54                   ; two bytes of BASIC's that it uses for arithmetic only

        org $0401
        dw nextl, 10            ; 10 SYS1037
        db $9E, "1037", 0
nextl:  dw 0

start:  lda T1                  ; chance: where the timer is
        ora #1                  ; (never 0: a shift register stays there)
        sta rnd
        ldx #0
s1:     jsr dice
        sta SCR,x
        jsr dice
        sta SCR+250,x
        jsr dice
        sta SCR+500,x
        jsr dice
        sta SCR+750,x
        inx
        cpx #250
        bne s1

gen:    jsr GETIN
        beq go
        cmp #3                  ; STOP
        bne start               ; any other key: afresh
        rts

go:     lda #0                  ; no counts
        tax
c1:     sta CNT,x
        sta CNT+$100,x
        sta CNT+$200,x
        sta CNT+$300,x
        sta CNT+$400,x
        inx
        bne c1

n1:     lda SCR,x               ; the living cells add to their neighbours: the first 250,
        cmp #LIVE
        bne n2
        inc CNT,x
        inc CNT+1,x
        inc CNT+2,x
        inc CNT+40,x
        inc CNT+42,x
        inc CNT+80,x
        inc CNT+81,x
        inc CNT+82,x
n2:     lda SCR+250,x           ;   the second,
        cmp #LIVE
        bne n3
        inc CNT+250,x
        inc CNT+251,x
        inc CNT+252,x
        inc CNT+290,x
        inc CNT+292,x
        inc CNT+330,x
        inc CNT+331,x
        inc CNT+332,x
n3:     lda SCR+500,x
        cmp #LIVE
        bne n4
        inc CNT+500,x
        inc CNT+501,x
        inc CNT+502,x
        inc CNT+540,x
        inc CNT+542,x
        inc CNT+580,x
        inc CNT+581,x
        inc CNT+582,x
n4:     lda SCR+750,x
        cmp #LIVE
        bne n5
        inc CNT+750,x
        inc CNT+751,x
        inc CNT+752,x
        inc CNT+790,x
        inc CNT+792,x
        inc CNT+830,x
        inc CNT+831,x
        inc CNT+832,x
n5:     inx
        cpx #250
        beq turn
        jmp n1

turn:   ldx #0                  ; the next generation, over the old one
t1:     lda CNT+41,x
        cmp #2
        beq t2                  ; as it is
        jsr born
        sta SCR,x
t2:     lda CNT+291,x
        cmp #2
        beq t3
        jsr born
        sta SCR+250,x
t3:     lda CNT+541,x
        cmp #2
        beq t4
        jsr born
        sta SCR+500,x
t4:     lda CNT+791,x
        cmp #2
        beq t5
        jsr born
        sta SCR+750,x
t5:     inx
        cpx #250
        bne t1
        jmp gen

; born: A = 3 gives a living cell, anything else an empty one
born:   cmp #3
        beq b1
        lda #32
        rts
b1:     lda #LIVE
        rts

; dice: a living cell one time in four, or an empty one. A shift register of 8 bits with 8 more behind it: the bit that falls
; out turns some of the others round
dice:   lda rnd
        lsr a
        ror rnd+1
        bcc d1
        eor #$B4
d1:     sta rnd
        and #3
        beq b1
        lda #32
        rts
