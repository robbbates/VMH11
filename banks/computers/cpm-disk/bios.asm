; The BIOS's half in 8080 code. It comes from the card with CP/M, as the sector after the BDOS.
;
; The ROM (z80.asm) does only what 8080 code cannot: a character in or out, and a record
; of 128 bytes to or from a sector of the card. Each of those is one byte here: a code that the
; 8080 has no instruction for. (A Z80 has one for each, so the ROM changes them once they are in RAM: see LOADSYS.)
; Everything else a BIOS does is here: which drive, track and sector, the tables that describe a
; drive, and getting CP/M going. So the shape of the drives can change with no change to the ROM.
;
; tools/card.py assembles this with tools/asm80.py and puts it on a card. It has these numbers
; too, and stops if the two do not agree.

bios    equ     0f400h          ; where this is
bdos    equ     bios-0e00h      ; the BDOS is 3.5K, just below it,
ccp     equ     bdos-0800h      ;   and the CCP 2K, below that
private equ     0fb00h          ; from here up the memory is the ROM's own

ndrives equ     16              ; A: to P:, which is all that CP/M 2.2 has letters for
blocks  equ     510             ; blocks of 16K on a drive: 255 tracks of 32K
dirents equ     512             ; directory entries: one block of them
dirmap  equ     080h            ;   (a bit for that block)
alvsize equ     (blocks+7)/8    ; a bit for each block

tconst  equ     08h             ; the ROM's calls: a key waiting?
tconin  equ     10h             ;   a key
tconout equ     18h             ;   a character out
tread   equ     20h             ;   a record from the card
twrite  equ     28h             ;   a record to the card
treload equ     30h             ;   CP/M from the card again

        org     bios
        jmp     boot            ; the 17 jumps that CP/M asks of a BIOS
wboote: jmp     wboot
        jmp     const
        jmp     conin
        jmp     conout
        jmp     list
        jmp     punch
        jmp     reader
        jmp     home
        jmp     seldsk
        jmp     settrk
        jmp     setsec
        jmp     setdma
        jmp     read
        jmp     write
        jmp     listst
        jmp     sectran

; ---- what CP/M last asked for
vdma:   dw      80h             ; where in memory the record is
vsect:  db      0               ; sector 0 to 255,
vtrk:   db      0               ;   track 0 to 255 (these two stay together, in this order),
vdrv:   db      0               ;   and drive 0 to 15

; ---- power-on and reset come here, with CP/M just loaded
boot:   lxi     sp,100h
        lxi     h,hello
boot1:  mov     a,m
        ora     a
        jz      boot2
        mov     c,a
        db      tconout
        inx     h
        jmp     boot1
boot2:  sta     3               ; the I/O byte, which nothing here uses
        sta     4               ; drive A:, user 0
        jmp     gocpm

; ---- a warm start: a program ended, or Ctrl-C. The program may have used the CCP's memory,
;      so the ROM reads CP/M from the card again.
wboot:  lxi     sp,100h
        db      treload
gocpm:  mvi     a,0c3h          ; the two jumps in page 0
        sta     0
        sta     5
        lxi     h,wboote
        shld    1
        lxi     h,bdos+6
        shld    6
        lxi     b,80h
        call    setdma
        call    tables
        lda     4               ; the drive and the user to start in
        mov     c,a
        jmp     ccp

; ---- each drive has a table of 16 bytes, in memory that is not on the card: 8 of zeros, which the BDOS works with, and
;      where four things are: a record of the directory, what a drive looks like, no checksums, and the drive's own map
tables: lxi     h,dphs
        lxi     d,alvs
        mvi     b,ndrives
tab1:   mvi     c,8
        xra     a
tab2:   mov     m,a
        inx     h
        dcr     c
        jnz     tab2
        mvi     m,dirbuf&255
        inx     h
        mvi     m,dirbuf/256
        inx     h
        mvi     m,dpb&255
        inx     h
        mvi     m,dpb/256
        inx     h
        mov     m,a
        inx     h
        mov     m,a
        inx     h
        mov     m,e
        inx     h
        mov     m,d
        inx     h
        push    h
        lxi     h,alvsize       ; the next drive's map is behind this one's
        dad     d
        xchg
        pop     h
        dcr     b
        jnz     tab1
        ret

; ---- the console is the ROM's
const:  db      tconst          ; A = 0FFh if a key is waiting, 0 if not
        ret
conin:  db      tconin          ; A = the key, of which CP/M wants seven bits
        ani     7fh
        ret
conout: db      tconout         ; sends C
        ret
reader: mvi     a,1ah           ; there is no reader: it is at its end
        ret
listst: xra     a               ; and no printer: it is never ready
list:
punch:  ret

; ---- the disk
home:   mvi     c,0
settrk: mov     a,c
        sta     vtrk
        ret
setsec: mov     a,c
        sta     vsect
        ret
setdma: mov     h,b
        mov     l,c
        shld    vdma
        ret
sectran: mov    h,b             ; sectors are not shuffled
        mov     l,c
        ret
seldsk: lxi     h,0             ; HL = the drive's table, or 0 if there is no such drive
        mov     a,c
        cpi     ndrives
        rnc
        sta     vdrv
        mov     l,a
        dad     h
        dad     h
        dad     h
        dad     h
        lxi     d,dphs
        dad     d
        ret

; A record is 128 bytes, and the card's sectors are 512: four records. The ROM keeps one sector
; in memory, and is told which sector, which quarter of it, and where the record is.
read:   call    where
        db      tread           ; A = 0, or 1 if the card failed
        ret
write:  call    where
        db      twrite          ; C says what kind of write it is: 1 is the directory
        ret

; A drive is 16,384 of the card's sectors: 256 tracks of 64. So the card's sector, counted from CP/M's first, is
; drive * 16384 + track * 64 + sector / 4, and it has 18 bits.
;   HL = the low 16 of them
;   B = the two above, times 2, and which half of the sector: 0 or 1
;   DE = where the record is
;   A = which quarter of that half, 0 or 80h
where:  lhld    vsect           ; H = track, L = sector
        mvi     b,2             ; HL / 4
wher1:  ora     a
        mov     a,h
        rar
        mov     h,a
        mov     a,l
        rar
        mov     l,a
        dcr     b
        jnz     wher1
        lda     vdrv
        rrc
        rrc                     ; the drive's last two bits are at the top now, and the others at the bottom
        mov     b,a
        ani     0c0h
        ora     h
        mov     h,a
        mov     a,b
        ani     3
        add     a
        mov     b,a
        xchg
        lhld    vdma
        xchg
        lda     vsect           ; its last bit says which quarter, and the one before it which half
        rrc
        ani     1
        ora     b
        mov     b,a
        lda     vsect
        rrc
        ani     80h
        ret

hello:  db      13,10,"CP/M 2.2 on VMH11",13,10,0

; ---- how a drive is laid out: the same for all of them
dpb:    dw      256             ; records on a track
        db      7,127,7         ; a block is 16K, and a directory entry names eight of them
        dw      blocks-1
        dw      dirents-1
        db      dirmap,0        ; the directory is the first block
        dw      0               ; no checksums of the directory. They are for a disk that is changed behind CP/M's back. The ROM
                                ;   does not read or write a card that it did not start, and it starts one only at a warm start
        dw      1               ; one track is kept back
glueend:

; ---- memory that this and CP/M fill in, from here up to the ROM's own. Nothing of it is on the card.
dirbuf  equ     glueend         ; a record of the directory
dphs    equ     dirbuf+128      ; the drives' tables
alvs    equ     dphs+16*ndrives ; and for each drive its map of the blocks in use
top     equ     alvs+alvsize*ndrives    ; and this must not be above private
