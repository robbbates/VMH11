; What a C program needs from an Apple 1: how it starts and ends, a line from the keyboard, and characters to the screen.
; For ca65, the assembler of cc65. Ours, and under this project's licence.

        .export   __STARTUP__ : absolute = 1    ; (cc65 wants this name to be somewhere)
        .export   _exit, _read, _write, _clrscr, _kbhit, _keypressed, _readkey
        .import   _main, initlib, donelib, zerobss, popax
        .importzp sp, ptr1, ptr2

KEY     = $D010                 ; the key, with bit 7 on
KEYWAIT = $D011                 ; bit 7: a key waits
ECHO    = $FFEF                 ; prints A
MONITOR = $FF1F
ROOM    = 76                    ; characters in a line
STACK   = $C000                 ; the C stack grows down from here

        .segment "STARTUP"
        cld
        ldx     #$FF
        txs
        jsr     zerobss
        lda     #<STACK
        sta     sp
        lda     #>STACK
        sta     sp+1
        jsr     initlib
        jsr     _main
_exit:  jsr     donelib
        jmp     MONITOR

        .code
; void clrscr(void)             an empty screen, the way a terminal of today is told
_clrscr:
        ldx     #0
@next:  lda     clear,x
        beq     @done
        jsr     ECHO
        inx
        bne     @next
@done:  rts

; unsigned char kbhit(void), keypressed(void)    does a key wait? The two are the same: cc65's name, and Jeff Tranter's
_kbhit:
_keypressed:
        ldx     #0
        lda     KEYWAIT
        asl     a               ; its bit 7 is the answer
        txa
        rol     a
        rts

; unsigned char readkey(void)   waits for a key, and does not show it
_readkey:
        lda     KEYWAIT
        bpl     _readkey
        lda     KEY
        and     #$7F
        ldx     #0
        rts

; int read(int file, void* buffer, unsigned size)
; cc65's library asks for one character at a time. So a whole line is taken from the keyboard first, where Backspace can still
; change it, and then handed out a character for each call
_read:  jsr     popax           ; (size is in A and X, and is 1 or more: it gets 1) the buffer
        sta     ptr1
        stx     ptr1+1
        jsr     popax           ; the file: there is only the keyboard
        lda     taken
        cmp     length
        bcc     @have
        jsr     getline
@have:  ldx     taken
        inc     taken
        lda     line,x
        ldy     #0
        sta     (ptr1),y
        ldx     #0
        lda     #1
        rts

; A line into LINE, with a newline at its end
getline:
        ldy     #0
        sty     taken
@key:   jsr     _readkey        ; (it leaves Y alone)
        cmp     #$0D
        beq     @enter
        cmp     #$5F            ; Backspace comes as this
        beq     @back
        cmp     #$20
        bcc     @key            ; other control keys: nothing
        cpy     #ROOM
        bcs     @key            ; no more room
        sta     line,y
        iny
        jsr     ECHO
        jmp     @key
@back:  tya
        beq     @key
        dey
        ldx     #0
@wipe:  lda     rub,x
        beq     @key
        jsr     ECHO
        inx
        bne     @wipe
@enter: jsr     ECHO
        lda     #$0A
        sta     line,y
        iny
        sty     length
        rts

; int write(int file, const void* buffer, unsigned size)
_write: sta     ptr2            ; size
        stx     ptr2+1
        jsr     popax
        sta     ptr1            ; buffer
        stx     ptr1+1
        jsr     popax           ; file: there is only the screen
        lda     ptr2
        pha                     ; size is also the answer: all of it was written
        lda     ptr2+1
        pha
        ldy     #0
@next:  lda     ptr2
        ora     ptr2+1
        beq     @done
        lda     (ptr1),y
        cmp     #$0A
        bne     @put
        lda     #$0D            ; an Apple 1's new line is a return
@put:   jsr     ECHO
        inc     ptr1
        bne     @same
        inc     ptr1+1
@same:  lda     ptr2
        bne     @low
        dec     ptr2+1
@low:   dec     ptr2
        jmp     @next
@done:  pla
        tax
        pla
        rts

        .rodata
clear:  .byte   $1B, "[2J", $1B, "[H", 0
rub:    .byte   $08, " ", $08, 0

        .bss
line:   .res    ROOM+1
length: .res    1               ; how long the line is, and how much of it was handed out
taken:  .res    1
