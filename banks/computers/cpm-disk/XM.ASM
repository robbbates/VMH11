; XM: files from a PC and back, by XMODEM and YMODEM, for CP/M 2.2 on VMH11.
;
;       XM R NAME.EXT   receive one file by XMODEM, as NAME.EXT
;       XM R            receive files by YMODEM: the PC says what they are called
;       XM R B:         the same, on to drive B:
;       XM S NAME.EXT   send one file by XMODEM
;       XM Y *.COM      send files by YMODEM, with their names
;
; ASM on the machine assembles it, and so does tools/asm80.py.
;
; XMODEM in short. A file goes in blocks:
;
;       SOH, for 128 bytes, or STX, for 1024
;       the block's number, from 1, and 255 less that number
;       the bytes
;       a CRC of two bytes, high half first
;
; The receiver starts it, by sending C every three seconds. To each block it answers ACK (good, go
; on) or NAK (bad, send that one again). After the last one the sender sends EOT. CAN stops it all.
; YMODEM sends one block more before each file, number 0, with the file's name and its length. After
; the last file comes a block 0 with no name.
;
; A file that comes in is NAME.$$$ until all of it is there. So a transfer that breaks off
; leaves an older NAME.EXT as it was.

bdos    equ     5
fcb1    equ     5ch             ; the CCP puts the letter R, S or Y here,
fcb2    equ     6ch             ;   and the file's name here

conout  equ     2               ; what is asked of the BDOS
print   equ     9
open    equ     15
close   equ     16
sfirst  equ     17
snext   equ     18
delete  equ     19
read    equ     20
write   equ     21
make    equ     22
rename  equ     23
setdma  equ     26
fsize   equ     35

soh     equ     1
stx     equ     2
ctrlc   equ     3
eot     equ     4
ack     equ     6
nak     equ     21
can     equ     24
ctrlz   equ     26

; ---- memory above the program. The CRC's table and the buffer start at a page
crchi   equ     0c00h           ; the high halves of the table, and in the next page the low ones
buf     equ     1000h           ; what came in and is not on the disk yet: 16K
bufend  equ     5000h
names   equ     5000h           ; Y: the names of the files to send, 11 bytes each

        org     100h
        lxi     sp,stack
        sub     a               ; which processor? The parity of 0 is even, says an 8080. A Z80 says here
        cpo     onz80           ;   that nothing overflowed, and that is the same flag, off
        call    mktab
        lxi     h,fcb2          ; keep the name: the CCP's place for it is wanted
        lxi     d,wanted
        mvi     b,12
        call    copy
        lda     fcb1+1
        cpi     'R'
        jz      recv
        cpi     'S'
        jz      send
        cpi     'Y'
        jz      ysend
        lxi     d,mhelp
        jmp     say

; ============================================================
;  XM R: receive
; ============================================================
recv:   mvi     b,0
        lda     wanted+1
        cpi     ' '
        jnz     recv1
        inr     b               ; no name: YMODEM will say
recv1:  mov     a,b
        sta     batch
        lxi     d,mgo
        call    prints
; ---- one file
rfile:  lxi     h,buf
        shld    bufp
        mvi     a,1
        sta     blk
        xra     a
        sta     head
        sta     known
        sta     tries
        mvi     a,'C'
        sta     ask
        lda     batch
        ora     a
        cz      create          ; the name is known: see now if there is room for it
asked:  lda     ask             ; ask for a block, and wait three seconds for its first byte
        call    tx
next:   mvi     a,30
        sta     limit
next1:  call    rx
        jc      again
        cpi     soh
        jz      short
        cpi     stx
        jz      long
        cpi     eot
        jz      ended
        cpi     can
        jz      stopd
        cpi     ctrlc
        jnz     next1           ; anything else is noise
stopd:  lxi     d,mstop
        jmp     fail

; ---- a block. It is taken in whole, on to the end of the buffer, before it is looked at
short:  lxi     b,128
        jmp     block
long:   lxi     b,1024
block:  mov     h,b
        mov     l,c
        shld    size
        mvi     a,10            ; from here on a second without a byte is a fault
        sta     limit
        call    rx
        jc      again
        sta     bno
        call    rx
        jc      again
        sta     bnc
        lhld    bufp
block1: call    rx              ; the bytes. This loop has to be done with one before the next is here
        jc      again
        mov     m,a
        inx     h
        dcx     b
        mov     a,b
        ora     c
        jnz     block1
        call    rx              ; and the CRC
        jc      again
        sta     crcin+1
        call    rx
        jc      again
        sta     crcin
        lxi     h,bno           ; is it a good one? The two numbers make 255 together,
        lda     bnc
        add     m
        inr     a
        jnz     bad
        call    crc             ;   and the CRC is what we make of the bytes
        lhld    crcin
        mov     a,h
        cmp     d
        jnz     bad
        mov     a,l
        cmp     e
        jnz     bad
        lda     bno             ; is it the one that is wanted?
        lxi     h,blk
        cmp     m
        jz      store
        inr     a
        cmp     m
        jnz     lost            ; one is missing, and nothing can bring it back
        lda     bno             ; It is the last one again: our ACK was lost on the way, so say it
        lxi     h,head          ;   again. Unless it is number 0, and there was none yet
        ora     m
        jz      header
good:   xra     a
        sta     tries
        mvi     a,ack
        call    tx
        jmp     next
bad:    call    quiet
again:  lxi     h,tries         ; ask again, 20 times at the most: a minute at the start
        inr     m
        mov     a,m
        cpi     20
        jc      asked
lost:   lxi     d,mlost
        jmp     fail

; ---- a good block stays where it is, and the buffer goes to the disk when it is full
store:  lda     batch           ; an XMODEM file, and nobody said what it is called?
        lxi     h,head
        ora     a
        jz      store1
        mov     a,m
        ora     a
        jz      noname
store1: lhld    size
        xchg
        lhld    bufp
        dad     d
        shld    bufp
        mov     a,h
        cpi     bufend/256
        cnc     flush
        lxi     h,blk
        inr     m
        mvi     a,nak
        sta     ask
wait1:  db      8,0             ; (a key waiting? No matter: when this is asked the ROM writes what it
        jmp     good            ;   still has of a sector to the card. It has to be over before our ACK)
noname: lxi     d,mname
        jmp     fail

; ---- write the buffer to the file, a record at a time
flush:  lhld    bufp
        shld    upto
        lxi     h,buf
flush1: shld    from
        xchg
        lhld    upto
        mov     a,e
        cmp     l
        jnz     flush2
        mov     a,d
        cmp     h
        jz      flush3
flush2: lda     known           ; YMODEM said how many records there are: no more than that
        ora     a
        jz      flush4
        lhld    recs
        mov     a,h
        ora     l
        jz      flush3
        dcx     h
        shld    recs
flush4: mvi     c,setdma
        call    bdos
        lxi     d,fcb
        mvi     c,write
        call    bdos
        ora     a
        jnz     full
        lhld    from
        lxi     d,128
        dad     d
        jmp     flush1
flush3: lxi     h,buf
        shld    bufp
        ret
full:   lxi     d,mfull
        jmp     fail

; ---- make WANTED's place on the disk: the same name, but .$$$
create: lxi     h,wanted
        call    setfcb
        lxi     h,fcb+9
        mvi     a,'$'
        mov     m,a
        inx     h
        mov     m,a
        inx     h
        mov     m,a
        mvi     c,delete
        lxi     d,fcb
        call    bdos
        call    newfcb
        lxi     d,fcb
        mvi     c,make
        call    bdos
        inr     a
        jz      full
        mvi     a,1
        sta     made
        ret

; ---- block 0: a name, a 0, and the length in digits
header: lxi     h,buf
        mov     a,m
        ora     a
        jz      lastf           ; no name: there are no more files
        lda     batch
        ora     a
        cnz     getnam
        lxi     h,buf           ; to the length, behind the name's 0
head1:  mov     a,m
        inx     h
        ora     a
        jnz     head1
        xchg                    ; DE goes along the digits
        lxi     h,0             ; C, H and L are the number, 24 bits
        mvi     c,0
head2:  ldax    d
        sui     '0'
        jc      head3
        cpi     10
        jnc     head3
        inx     d
        sta     known           ; (a digit was there. If it is a 0, see below)
        push    d
        push    psw
        mov     d,h             ; times 10: 4 times, once more, and all of that twice
        mov     e,l
        mov     b,c
        call    twice
        call    twice
        dad     d
        mov     a,c
        adc     b
        mov     c,a
        call    twice
        pop     psw
        mov     e,a
        mvi     d,0
        dad     d
        mov     a,c
        aci     0
        mov     c,a
        pop     d
        mvi     a,1
        sta     known
        jmp     head2
head3:  lxi     d,127           ; a record is 128 bytes: add 127, and divide by 128. That is twice
        dad     d               ;   the number, without its lowest byte
        mov     a,c
        aci     0
        mov     c,a
        call    twice
        mov     l,h
        mov     h,c
        shld    recs
        mvi     a,1
        sta     head
        lda     batch
        ora     a
        cnz     create
        xra     a
        sta     tries
        mvi     a,ack           ; and now the file itself
        call    tx
        jmp     asked
twice:  dad     h
        mov     a,c
        ral
        mov     c,a
        ret
lastf:  mvi     a,ack
        call    tx
        jmp     done

; ---- the name in block 0 becomes WANTED: 8 letters and 3, capitals, and no path before them
getnam: lxi     h,buf
        push    h
getn1:  mov     a,m             ; the name starts after the last / or \
        inx     h
        cpi     '/'
        jz      getn2
        cpi     5ch
        jnz     getn3
getn2:  pop     b
        push    h
getn3:  ora     a
        jnz     getn1
        lxi     h,wanted+1      ; all spaces first
        mvi     b,11
getn4:  mvi     m,' '
        inx     h
        dcr     b
        jnz     getn4
        pop     d
        lxi     h,wanted+1
        mvi     b,8
getn5:  ldax    d
        inx     d
        ora     a
        rz
        cpi     '.'
        jz      getn7
        call    letter
        dcr     b               ; (past 8 letters the rest are left out)
        jm      getn6
        mov     m,a
        inx     h
        jmp     getn5
getn6:  mvi     b,0
        jmp     getn5
getn7:  lxi     h,wanted+11     ; after a dot: the three. A second dot starts them again, so that they
        mvi     m,' '           ;   are what is behind the last
        dcx     h
        mvi     m,' '
        dcx     h
        mvi     m,' '
        mvi     b,3
        jmp     getn5
; ---- A = a letter for a file's name. What CP/M does not take becomes -
letter: cpi     'a'
        jc      lett1
        cpi     'z'+1
        jnc     lett2
        sui     20h
        ret
lett1:  cpi     '!'
        jc      lett2
        push    h
        push    b
        lxi     h,badset
        mvi     b,badend-badset
lett3:  cmp     m
        jz      lett4
        inx     h
        dcr     b
        jnz     lett3
        pop     b
        pop     h
        ret
lett4:  pop     b
        pop     h
lett2:  mvi     a,'-'
        ret
badset: db      '<>,;:=?*[]'
badend:

; ---- EOT: the file is all here. Close it, give it its name, and only then say ACK
ended:  call    flush
        lxi     d,fcb
        mvi     c,close
        call    bdos
        inr     a
        jz      full
        call    final           ; the older one goes,
        mvi     c,delete
        lxi     d,fcb
        call    bdos
        lxi     h,fcb           ; and .$$$ gets its name: the old name, and the new one 16 bytes on
        lxi     d,fcb+16
        mvi     b,12
        call    copy
        lxi     h,fcb+9
        mvi     a,'$'
        mov     m,a
        inx     h
        mov     m,a
        inx     h
        mov     m,a
        mvi     c,rename
        lxi     d,fcb
        call    bdos
        xra     a
        sta     made
        mvi     a,ack
        call    tx
        mvi     a,1             ; YMODEM: there may be more, and they have names of their own
        sta     batch
        lda     head
        ora     a
        jnz     rfile
done:   lxi     d,mdone
        jmp     over
final:  lxi     h,wanted
setfcb: lxi     d,fcb           ; FCB = the 12 bytes at HL, and zeros
        mvi     b,12
        call    copy
newfcb: lxi     h,fcb+12
        mvi     b,24
newf1:  mvi     m,0
        inx     h
        dcr     b
        jnz     newf1
        ret

; ============================================================
;  XM S and XM Y: send
; ============================================================
send:   xra     a
        sta     ymode
        call    final
        call    opened
        lxi     d,mgo
        call    prints
        call    start
        call    body
        jmp     done

opened: lxi     d,fcb
        mvi     c,open
        call    bdos
        inr     a
        rnz
nofile: lxi     d,mnof
        jmp     fail

ysend:  mvi     a,1
        sta     ymode
        lxi     h,names         ; First all the names, for a search cannot go on once a file was opened
        shld    list
        call    final
        lxi     d,80h
        mvi     c,setdma
        call    bdos
        lxi     d,fcb
        mvi     c,sfirst
ysend1: call    bdos
        inr     a
        jz      ysend2
        dcr     a               ; the entry is one of four in the record: the A'th, 32 bytes each
        rrc
        rrc
        rrc
        adi     81h
        mov     l,a
        mvi     h,0
        xchg
        lhld    list
        xchg
        mvi     b,11
ysend3: mov     a,m             ; (bit 7 of a letter can be a mark, such as "read only")
        ani     7fh
        stax    d
        inx     h
        inx     d
        dcr     b
        jnz     ysend3
        xchg
        shld    list
        lxi     d,fcb
        mvi     c,snext
        jmp     ysend1
ysend2: lhld    list
        mvi     m,0             ; the end of the list
        lxi     h,names
        shld    list
        mov     a,m
        ora     a
        jz      nofile
        lxi     d,mgo
        call    prints
        call    start
ysend4: lhld    list            ; ---- one file
        mov     a,m
        ora     a
        jz      ysend6
        lxi     d,wanted+1
        mvi     b,11
        call    copy
        shld    list
        call    header0
        call    final
        call    opened
        call    start           ; its C, for the file itself
        call    body
        call    start           ; and the next C, for the next block 0
        jmp     ysend4
ysend6: call    clear           ; no more: a block 0 with nothing in it
        call    block0
        jmp     done

; ---- wait for the C, or for the NAK of a receiver that only knows plain sums
start:  mvi     a,30
        sta     limit
        xra     a
        sta     tries
start1: call    rx
        jnc     start2
        lxi     h,tries
        inr     m
        mov     a,m
        cpi     20
        jc      start1
        jmp     lost
start2: cpi     ctrlc
        jz      stopd
        cpi     can
        jz      stopd
        cpi     nak
        jz      start3
        cpi     'C'
        jnz     start1
start3: sta     ask
        mvi     a,1
        sta     blk
        ret

; ---- the file's blocks, and EOT. Eight records are read at a time. By YMODEM those go as one block
body:   lxi     h,buf
        mvi     b,0             ; B counts them
body1:  push    b
        push    h
        xchg
        mvi     c,setdma
        call    bdos
        lxi     d,fcb
        mvi     c,read
        call    bdos
        pop     h
        pop     b
        ora     a
        jnz     body2           ; the file is at its end
        lxi     d,128
        dad     d
        inr     b
        mov     a,b
        cpi     8
        jnz     body1
body2:  lxi     h,buf
        shld    bufp
        lda     ymode
        ora     a
        jz      body3
        mov     a,b
        cpi     8
        jnz     body3
        lxi     h,1024
        call    sendb
        jmp     body
body3:  mov     a,b
        cpi     8
        push    psw             ; (Z: there may be more after these)
body4:  mov     a,b
        ora     a
        jz      body5
        push    b
        lxi     h,128
        call    sendb
        lhld    bufp
        lxi     d,128
        dad     d
        shld    bufp
        pop     b
        dcr     b
        jmp     body4
body5:  pop     psw
        jz      body
        xra     a               ; the end
        sta     tries
body6:  mvi     a,eot
        call    tx
        call    reply
        jnz     body6
        ret

; ---- send the block of HL bytes at BUFP, again and again until it got through
sendb:  shld    size
        xra     a
        sta     tries
sendb1: call    crc             ; (it is also in CRCOUT, and the plain sum in SUM)
        lhld    size
        mov     a,h             ; 0 for 128, and 4 for 1024
        ora     a
        mvi     a,soh
        jz      sendb2
        mvi     a,stx
sendb2: call    tx
        lda     blk
        call    tx
        lda     blk
        cma
        call    tx
        lhld    size
        mov     b,h
        mov     c,l
        lhld    bufp
sendb3: mov     a,m
        call    tx
        inx     h
        dcx     b
        mov     a,b
        ora     c
        jnz     sendb3
        lda     ask
        cpi     nak
        jz      sendb4
        lda     crcout+1
        call    tx
        lda     crcout
        call    tx
        jmp     sendb5
sendb4: call    sum
        call    tx
sendb5: call    reply
        jnz     sendb1
        lxi     h,blk
        inr     m
        ret

; ---- what does the receiver say? Z: ACK. Not Z: send it again
reply:  mvi     a,100
        sta     limit
reply1: call    rx
        jc      reply2
        cpi     ack
        rz
        cpi     can
        jz      stopd
        cpi     nak
        jnz     reply1
reply2: lxi     h,tries
        inr     m
        mov     a,m
        cpi     20
        jnc     lost
        ora     a               ; (it is not 0)
        ret

; ---- block 0 for the file WANTED: NAME.EXT, a 0, and its length
header0:
        call    final
        lxi     d,fcb
        mvi     c,fsize
        call    bdos
        call    clear
        lxi     d,buf
        lxi     h,wanted+1
        mvi     b,8
        call    word
        lda     wanted+9
        cpi     ' '
        jz      hdr1
        mvi     a,'.'
        stax    d
        inx     d
        lxi     h,wanted+9
        mvi     b,3
        call    word
hdr1:   inx     d
        lhld    fcb+33          ; the number of records. 128 times that is half of 256 times it
        mov     a,h
        ora     a
        rar
        mov     c,a             ; C, H and L: 24 bits
        mov     a,l
        rar
        mov     h,a
        mvi     a,0
        rar
        mov     l,a
        call    decim
block0: xra     a
        sta     blk
        lxi     h,buf
        shld    bufp
        lxi     h,128
        jmp     sendb
word:   mov     a,m             ; B letters from HL to DE, but no spaces
        inx     h
        cpi     ' '
        jz      word1
        stax    d
        inx     d
word1:  dcr     b
        jnz     word
        ret
clear:  lxi     h,buf           ; 128 zeros
        mvi     b,128
clear1: mvi     m,0
        inx     h
        dcr     b
        jnz     clear1
        ret
; C, H and L in digits, to DE. It is divided by 10 until nothing is left, and the last digit comes first
decim:  push    d
        mvi     b,0             ; how many digits
decim1: mvi     e,24            ; 24 times: all of it one bit to the left, into D,
        mvi     d,0
decim2: dad     h
        mov     a,c
        ral
        mov     c,a
        mov     a,d
        ral
        mov     d,a
        sui     10              ;   and where 10 goes into D, a 1 into the number
        jc      decim3
        mov     d,a
        inx     h
decim3: dcr     e
        jnz     decim2
        mov     a,d
        adi     '0'
        pop     d
        push    psw
        push    d
        inr     b
        mov     a,c
        ora     h
        ora     l
        jnz     decim1
        pop     d
decim4: pop     psw
        stax    d
        inx     d
        dcr     b
        jnz     decim4
        ret

; ============================================================
;  The pieces of both
; ============================================================
; ---- The line. A program that asks CP/M for a key gets seven bits. So these three go to VMH11's
;      ROM, as the BIOS itself does: codes that an 8080 has no instruction for (see BIOS.ASM).
;      A Z80 has one for each, so its ROM has other codes, of two bytes: that is what the zeros beside
;      them leave room for. To run this program on another CP/M machine, the six places that ONZ80 changes are what to change.
; RX: A = the next byte. The carry is on if none came in LIMIT tenths of a second.
;     BC, DE and HL stay
rx:     db      8,0             ; is one waiting?
        ora     a
        jz      rx1
get1:   db      10h,0           ; then take it: all eight bits
        ora     a
        ret
rx1:    push    b
        push    d
        lda     limit
        mov     b,a
rx2:    lxi     d,tenth
rx3:    db      8,0
        ora     a
        jnz     rx4
        dcx     d
        mov     a,d
        ora     e
        jnz     rx3
        dcr     b
        jnz     rx2
        pop     d
        pop     b
        stc
        ret
rx4:    pop     d
        pop     b
get2:   db      10h,0
        ora     a
        ret
tenth   equ     5200            ; so many times round RX3 are a tenth of a second
; TX: send A. BC, DE and HL stay
tx:     push    b
        mov     c,a
put1:   db      18h,0
        pop     b
        ret
; ONZ80: the Z80's ROM is the one that runs this: put its codes in. (SHLD stores L first)
onz80:  lxi     h,88edh         ; is a key waiting?
        shld    wait1
        shld    rx
        shld    rx3
        lxi     h,86edh         ; a key
        shld    get1
        shld    get2
        lxi     h,89edh         ; a character out
        shld    put1
        ret
; QUIET: drop what comes, until nothing has for a tenth of a second
quiet:  mvi     a,1
        sta     limit
quiet1: call    rx
        jnc     quiet1
        ret

; ---- DE, and CRCOUT, = the CRC of the SIZE bytes at BUFP. They start at a multiple of 128.
;      The divisor is 11021 in hex. A step of eight bits is looked up: the high half of what there is
;      so far, XOR the next byte, says what to XOR in
crc:    lhld    size            ; how many times 128
        dad     h
        mov     a,h
        sta     parts
        lhld    bufp
        mov     b,h
        mov     c,l
        lxi     d,0
crc1:   ldax    b
        xra     d
        mov     l,a
        mvi     h,crchi/256
        mov     a,e
        xra     m
        mov     d,a
        inr     h
        mov     e,m
        inx     b
        mov     a,c
        ani     7fh
        jnz     crc1
        lxi     h,parts
        dcr     m
        jnz     crc1
        xchg
        shld    crcout
        xchg
        ret
; ---- the table for it: for each byte, what eight steps of one bit make of it
mktab:  lxi     b,crchi
mktab1: mov     h,c
        mvi     l,0
        mvi     e,8
mktab2: dad     h
        jnc     mktab3
        mov     a,h
        xri     10h
        mov     h,a
        mov     a,l
        xri     21h
        mov     l,a
mktab3: dcr     e
        jnz     mktab2
        mov     a,h
        stax    b
        inr     b
        mov     a,l
        stax    b
        dcr     b
        inr     c
        jnz     mktab1
        ret
; ---- A = the plain sum of the SIZE bytes at BUFP
sum:    lhld    size
        mov     b,h
        mov     c,l
        lhld    bufp
        mvi     d,0
sum1:   mov     a,d
        add     m
        mov     d,a
        inx     h
        dcx     b
        mov     a,b
        ora     c
        jnz     sum1
        mov     a,d
        ret

copy:   mov     a,m             ; B bytes from HL to DE
        stax    d
        inx     h
        inx     d
        dcr     b
        jnz     copy
        ret
prints: mvi     c,print
        jmp     bdos

; ---- It is over, well or badly. DE = what to say. If it is badly, CAN tells the PC, and what there
;      is of the file goes. Then a second, for the PC's program to end: it would take the words
fail:   push    d
        call    quiet
        mvi     a,can
        call    tx
        mvi     a,can
        call    tx
        mvi     a,can
        call    tx
        lda     made
        ora     a
        jz      fail1
        lxi     d,fcb
        mvi     c,close
        call    bdos
        mvi     c,delete
        lxi     d,fcb
        call    bdos
fail1:  pop     d
over:   push    d
        mvi     a,10
        sta     limit
over1:  call    rx
        jnc     over1
        pop     d
say:    call    prints
        jmp     0

mhelp:  db      'XM R name      receive by XMODEM',13,10
        db      'XM R           receive by YMODEM: the PC has the names',13,10
        db      'XM S name      send by XMODEM',13,10
        db      'XM Y names     send by YMODEM, as in XM Y *.COM$'
mgo:    db      'Start it on the PC (Ctrl-C stops)',13,10,'$'
mstop:  db      'Stopped$'
mlost:  db      'Gave up$'
mfull:  db      'Disk or directory full$'
mnof:   db      'Not found$'
mname:  db      'Needs a name$'
mdone:  db      'Done$'

made:   db      0               ; 1 while there is a .$$$ file

; ---- what is only filled in as it runs
wanted: ds      12              ; the file's drive and name
fcb:    ds      36
batch:  ds      1               ; the names come from the PC
head:   ds      1               ; this file had a block 0
known:  ds      1               ;   with a length in it,
recs:   ds      2               ;   of so many records, less those that are written
blk:    ds      1               ; the number of the next block
bno:    ds      1               ; the number that came, and what came after it
bnc:    ds      1
crcin:  ds      2
crcout: ds      2
size:   ds      2               ; how long the block is
parts:  ds      1
bufp:   ds      2               ; where the next block goes in the buffer, or where the one to send is
from:   ds      2
upto:   ds      2
ask:    ds      1               ; what a block is asked for with: C, or NAK
tries:  ds      1
limit:  ds      1               ; how long RX waits
ymode:  ds      1
list:   ds      2
        ds      64
stack:
        end     100h
