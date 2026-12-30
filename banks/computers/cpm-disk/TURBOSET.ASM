; TURBOSET: set up Turbo Pascal 3 for this terminal, 80 columns by 24 lines, with ANSI codes.
;
;       TURBOSET        changes TURBO.COM on the drive that it is started from
;
; Turbo Pascal is Borland's, and not on the card: bring your own TURBO.COM, TURBO.MSG and TURBO.OVR. As it
; comes it knows of no terminal, and its editor cannot run. Borland's TINST asks for every code of the
; terminal, one by one, and puts them into TURBO.COM. This does the same with one table, below.
;
; ASM on the machine assembles it, and so does tools/asm80.py. An 8080 can run it, but not Turbo Pascal.

bdos    equ     5
dma     equ     80h
open    equ     15
close   equ     16
readr   equ     33              ; a record by its number
writer  equ     34
base    equ     100h            ; where record 0 of a .COM file runs

        org     100h
        lxi     d,fcb
        mvi     c,open
        call    bdos
        inr     a
        lxi     d,mnone
        jz      say
        lxi     h,0             ; is it Turbo Pascal 3? Record 0 has this in it
        call    get
        lxi     h,dma+0fh
        lxi     d,mark
        mvi     b,16
check:  ldax    d
        cmp     m
        jnz     wrong
        inx     h
        inx     d
        dcr     b
        jnz     check
; ---- the table: for each piece, where it goes, how long it is, and the bytes. A length of 0 ends it
        lxi     h,table
piece:  mov     e,m
        inx     h
        mov     d,m
        inx     h
        mov     b,m
        inx     h
        mov     a,b
        ora     a
        jz      done
byte:   mov     a,m             ; one byte, to the address DE of the program
        push    h
        push    d
        push    b
        sta     value
        lxi     h,-base
        dad     d               ; HL = how far into the file
        mov     a,l
        ani     7fh
        sta     place
        dad     h               ; H = which record
        mov     l,h
        mvi     h,0
        call    get
        lda     place
        ori     80h             ; (the record is at 80H)
        mov     l,a
        mvi     h,0
        lda     value
        mov     m,a
        mvi     c,writer
        lxi     d,fcb
        call    bdos
        ora     a
        jnz     bad
        pop     b
        pop     d
        pop     h
        inx     h
        inx     d
        dcr     b
        jnz     byte
        jmp     piece
done:   lxi     d,fcb
        mvi     c,close
        call    bdos
        lxi     d,mdone
        jmp     say
bad:    lxi     d,mbad
        jmp     say
wrong:  lxi     d,mwrong
say:    lxi     sp,stack
        mvi     c,9
        call    bdos
        rst     0
; ---- record HL of the file, to 80H
get:    shld    rec
        mvi     c,readr
        lxi     d,fcb
        call    bdos
        ora     a
        rz
        jmp     bad

mark:   db      '(C) 1985 BORLAND'
value:  db      0
place:  db      0
fcb:    db      0,'TURBO   COM',0,0,0,0
        dw      0,0,0,0,0,0,0,0
        db      0
rec:    dw      0
        db      0
mnone:  db      'No TURBO.COM here$'
mwrong: db      'This TURBO.COM is not version 3 for CP/M-80$'
mbad:   db      'The disk is full, or read-only$'
mdone:  db      'TURBO.COM is set up for 80 by 24, ANSI$'

; ---- what Turbo Pascal wants to know. Each string starts with its length
table:  dw      153h            ; the terminal's name, that it shows when it starts
        db      21,20,'VMH11: ANSI, 80 x 24'
        dw      124h            ; how many MHz: this is what DELAY counts by
        db      1,2
        dw      168h            ; columns and lines
        db      2,80,24
        dw      16bh            ; what it sends when it starts: plain letters
        db      4,3,27,'[m'
        dw      17bh            ; and when it ends
        db      4,3,27,'[m'
        dw      18bh            ; to place the cursor: ESC [ line ; column H,
        db      9,8,27,'[00;00H'
        dw      19bh            ;   with both in digits, counted from 1, the column's last digit seventh and the
        db      5,0,1,1,7,4     ;   line's fourth
        dw      1a2h            ; the cursor to the top left
        db      4,3,27,'[H'
        dw      1a8h            ; clear the screen
        db      5,4,27,'[2J'
        dw      1aeh            ; put in a line
        db      4,3,27,'[L'
        dw      1b4h            ; take one out
        db      4,3,27,'[M'
        dw      1bch            ; clear to the end of the line
        db      4,3,27,'[K'
        dw      1c2h            ; bright letters, for what stands out
        db      5,4,27,'[1m'
        dw      1c8h            ; and plain ones
        db      4,3,27,'[m'
        dw      0
        db      0

        ds      64
stack   equ     $
        end
