; The devices of a PDP-11/40, tried one after another: what each register says after each thing done to it, and which interrupts come
; and in what order. tools/test_pdp11.py runs it on the ROM, and it printed the same on SIMH's 11/40: devices.txt
;
; It starts as the disk's first sector, and reads the rest of itself. The work is a list: a word that says what to do, and
; words that go with it. r5 walks along the list.
ps   = 177776
tks  = 177560
tkb  = 177562
tps  = 177564
tpb  = 177566
lks  = 177546
sr   = 177570
rkds = 177400
rker = 177402
rkcs = 177404
rkwc = 177406
rkba = 177410
rkda = 177412
stack = 20000
buf  = 20000                    ; 512 words
buf2 = 24000

start:  nop
        br   go
        .word trapped, 341         ; 4: no such address, or an odd one. PS says which trap it was
        .word trapped, 342         ; 10
        .word trapped, 343         ; 14
        .word trapped, 344         ; 20
        .word 0, 0
        .word trapped, 345         ; 30
        .word trapped, 346         ; 34
        .word 0, 0, 0, 0, 0, 0, 0, 0
        .word tti, 341          ; 60
        .word tto, 341          ; 64
        .word 0, 0, 0, 0
        .word clock, 341        ; 100
go:     mov  #stack, sp
        mov  #disk, @#220
        mov  #341, @#222
        mov  #rkda, r1          ; the rest of the program: sectors 1 to 7, to 1000
        mov  #1, (r1)
        mov  #1000, -(r1)
        mov  #-3400, -(r1)
        mov  #5, -(r1)
load:   tstb (r1)
        bpl  load
        jmp  @#main


        .org 1000
; ---- the handlers. A trap prints itself, with the PC and the PS it pushed. An interrupt puts itself in the log
trapped: mov  @#ps, -(sp)
        mov  r0, -(sp)
        mov  2(sp), r0
        bic  #177770, r0
        asl  r0
        mov  names(r0), r0
        jsr  pc, prtext
        mov  4(sp), r0
        jsr  pc, octal
        mov  6(sp), r0
        jsr  pc, octal
        mov  (sp)+, r0
        tst  (sp)+
        rti
names:  .word 0, n4, n10, n14, n20, n30, n34
n4:     .ascii " trap 4\0"
n10:    .ascii " trap 10\0"
n14:    .ascii " trap 14\0"
n20:    .ascii " trap 20\0"
n30:    .ascii " trap 30\0"
n34:    .ascii " trap 34\0"
        .even
tti:    movb @#tkb, @r4         ; the key itself
        tstb (r4)+
        movb #60, (r4)+
        rti
tto:    movb #64, (r4)+
        bic  #100, @#tps
        rti
disk:   movb #220, (r4)+
        rti
clock:  movb #100, (r4)+
        clr  @#lks
        rti

; ---- printing
put:    tstb @#tps
        bpl  put
        movb r0, @#tpb
        rts  pc
prtext: mov  r1, -(sp)          ; the text at r0, up to a 0
        mov  r0, r1
prt1:   movb (r1)+, r0
        beq  prt2
        jsr  pc, put
        br   prt1
prt2:   mov  (sp)+, r1
        rts  pc
octal:  mov  r1, -(sp)          ; a space, and r0 in octal
        mov  r2, -(sp)
        mov  r0, r1
        mov  #40, r0
        jsr  pc, put
        clr  r0
        mov  #6, r2
        sec
        rol  r1
        br   oct2
oct1:   clr  r0
        asl  r1
        rol  r0
        asl  r1
        rol  r0
        asl  r1
oct2:   rol  r0
        cmp  r2, #6
        bne  oct3
        bic  #1, r1             ; (the first digit is one bit, and the 1 that SEC put in goes)
oct3:   add  #60, r0
        jsr  pc, put
        sob  r2, oct1
        mov  (sp)+, r2
        mov  (sp)+, r1
        rts  pc

; ---- the list
main:   mov  #log, r4
        mov  #list, r5
step:   mov  (r5)+, r0
        jmp  @ops(r0)
ops:    .word o_end, o_say, o_set, o_setb, o_get, o_done, o_pause, o_log, o_go, o_fill, o_sum, o_new
end  = 0
say  = 2                        ; a new line, and this text
set  = 4                        ; address, word
setb = 6                        ; address, byte
get  = 10                       ; address, mask: print the word there but for the mask's bits
done = 12                       ; address: wait for its bit 7
pause = 14                      ; a tenth of a second or so
plog = 16                       ; print the log
call = 20                       ; address: go there. It ends with RTS PC
fill = 22                       ; address, word: 1,000 words there, each 7 more than the one before
sum  = 24                       ; address, how many words: print their sum
new  = 26                       ; address, how many words of 125252

o_end:  mov  #1, r0
        halt
o_say:  mov  #nl, r0
        jsr  pc, prtext
        mov  (r5)+, r0
        jsr  pc, prtext
        br   step
nl:     .ascii "\r\n\0"
        .even
o_set:  mov  (r5)+, r1
        mov  (r5)+, (r1)
        br   step
o_setb: mov  (r5)+, r1
        movb (r5)+, (r1)
        tstb (r5)+
        br   step
o_get:  mov  @(r5)+, r0
        bic  (r5)+, r0
        jsr  pc, octal
        br   step
o_done: mov  (r5)+, r1
odone1: tstb (r1)
        bpl  odone1
        br   step
o_pause: mov  #40000., r1
opaus1: sob  r1, opaus1
        br   step
o_log:  mov  #log, r3
olog1:  cmp  r3, r4
        beq  olog2
        movb (r3)+, r0
        bic  #177400, r0
        jsr  pc, octal
        br   olog1
olog2:  mov  #log, r4
        jmp  step
o_go:   jsr  pc, @(r5)+
        jmp  step
o_fill: mov  (r5)+, r1
        mov  (r5)+, r2
        mov  #1000., r3
ofill1: mov  r2, (r1)+
        add  #7, r2
        sob  r3, ofill1
        jmp  step
o_sum:  mov  (r5)+, r1
        mov  (r5)+, r2
        clr  r0
osum1:  add  (r1)+, r0
        sob  r2, osum1
        jsr  pc, octal
        jmp  step
o_new:  mov  (r5)+, r1
        mov  (r5)+, r2
onew1:  mov  #125252, (r1)+
        sob  r2, onew1
        jmp  step

list:   .word say, t1, done, tps, call, first, get, lks, 0, get, tks, 0, done, tps, get, tps, 0, get, sr, 0, get, rkcs, 0, get, rker, 0
        .word get, rkba, 0, get, rkda, 0, get, rkds, 37, get, ps, 0
        .word say, t2, call, odd, call, nomem, call, nodev, call, nodevb, call, jodd
        .word call, tr10, call, tr10a, call, tr14, call, tr20, call, tr30, call, tr34
        .word say, t3, set, sr, 177777, get, sr, 0, set, rkds, 177777, get, rkds, 37, set, rker, 177777, get, rker, 0
        .word set, tks, 177676, get, tks, 0, set, lks, 177477, get, lks, 0, set, rkwc, 123456, get, rkwc, 0, setb, 177407, 1
        .word get, rkwc, 0, set, rkba, 54321, get, rkba, 0, set, rkda, 177777, get, rkda, 0
        .word set, rkcs, 170076, get, rkcs, 0, setb, 177405, 1, get, rkcs, 0, set, rkcs, 0, get, rkcs, 0
        .word say, t4, set, ps, 0, done, tps, set, tps, 100, pause, get, tps, 0, plog, set, ps, 200, set, tps, 100, pause, plog
        .word set, ps, 0, pause, plog
        .word say, t5, set, lks, 100, call, key2, plog, set, ps, 300, set, lks, 100, done, lks, plog, get, lks, 0
        .word set, ps, 240, plog, set, ps, 340, set, lks, 100, done, lks, set, lks, 0, set, ps, 0, plog
        .word set, lks, 0, done, lks, get, lks, 0, call, waits, plog
        .word say, t6, set, ps, 340, set, lks, 100, done, lks, set, rkcs, 100, set, tps, 100, pause, set, ps, 0, plog
        .word set, ps, 240, set, rkcs, 0, set, rkcs, 100, plog, set, ps, 200, plog, set, rkcs, 100, plog, set, rkcs, 0
        .word say, t7, call, ptest, get, ps, 0, call, ptest2, get, ps, 0
; a sector and a half written, and read back over something else
        .word say, t8, fill, buf, 1000, set, rkda, 26, set, rkba, buf, set, rkwc, -600, set, rkcs, 3, done, rkcs
        .word get, rkcs, 0, get, rker, 0, get, rkwc, 0, get, rkba, 0, get, rkda, 0
        .word new, buf2, 1000, set, rkda, 26, set, rkba, buf2, set, rkwc, -1000, set, rkcs, 5, done, rkcs
        .word get, rkcs, 0, get, rkwc, 0, get, rkba, 0, get, rkda, 0, sum, buf, 600, sum, buf2, 600, sum, buf2, 1000
        .word new, buf2, 1000, set, rkda, 27, set, rkba, buf2, set, rkwc, -3, set, rkcs, 105, pause, plog, sum, buf2, 3, sum, buf2, 4
        .word get, rkcs, 0, get, rkda, 0, get, rkds, 37
; a check: the same, one word different, and with "stop there"
        .word say, t9, set, rkda, 26, set, rkba, buf, set, rkwc, -600, set, rkcs, 7, done, rkcs, get, rkcs, 0, get, rker, 0
        .word get, rkwc, 0, get, rkba, 0, get, rkda, 0
        .word set, 21002, 5, set, rkda, 26, set, rkba, buf, set, rkwc, -600, set, rkcs, 7, done, rkcs, get, rkcs, 0
        .word get, rker, 0, get, rkwc, 0, get, rkba, 0, get, rkda, 0
        .word set, rkda, 26, set, rkba, buf, set, rkwc, -600, set, rkcs, 407, done, rkcs, get, rkcs, 0
        .word get, rker, 0, get, rkwc, 0, get, rkba, 0, get, rkda, 0
        .word set, rkda, 26, set, rkwc, -600, set, rkcs, 13, done, rkcs, get, rkcs, 0, get, rker, 0, get, rkwc, 0, get, rkda, 0
; what cannot be: no such sector, no such cylinder, past the end, no such memory
        .word say, t10, set, rkda, 14, set, rkcs, 5, done, rkcs, get, rkcs, 0, get, rker, 0, get, rkda, 0
        .word set, rkda, 14540, set, rkcs, 5, done, rkcs, get, rkcs, 0, get, rker, 0, set, rkcs, 1, get, rkcs, 0, get, rker, 0
        .word get, rkda, 0
        .word set, rkda, 14533, set, rkba, buf, set, rkwc, -1000, set, rkcs, 5, done, rkcs, get, rkcs, 0, get, rker, 0
        .word get, rkwc, 0, get, rkba, 0, get, rkda, 0, set, rkcs, 1
        .word set, rkda, 26, set, rkba, 157700, set, rkwc, -400, set, rkcs, 5, done, rkcs, get, rkcs, 0, get, rker, 0
        .word get, rkwc, 0, get, rkba, 0, get, rkda, 0, sum, 157700, 40, set, rkcs, 1
        .word set, rkda, 26, set, rkba, 157000, set, rkwc, -401, set, rkcs, 5, done, rkcs, get, rkcs, 0, get, rker, 0
        .word get, rkwc, 0, get, rkba, 0, get, rkda, 0, set, rkcs, 1
; the other drives: 3 is written, and is not 0
        .word say, t11, set, 21002, 1234, set, rkda, 60026, set, rkba, buf+400, set, rkwc, -400, set, rkcs, 103, pause, plog
        .word get, rkcs, 0, get, rkds, 37, get, rkda, 0, set, rkcs, 0
        .word set, rkda, 26, set, rkba, buf2, set, rkwc, -400, set, rkcs, 5, done, rkcs, sum, buf2, 400
        .word set, rkda, 60026, set, rkba, buf2, set, rkwc, -400, set, rkcs, 5, done, rkcs, sum, buf2, 400, sum, buf+400, 400
        .word say, t12, set, rkda, 100, set, rkcs, 11, pause, get, rkcs, 0, get, rkda, 0, set, rkcs, 15, pause, get, rkcs, 0
        .word say, t13, call, key, get, tks, 0, get, tkb, 0, get, tks, 0
        .word say, t14, set, tks, 100, call, key2, plog, set, ps, 340, call, key3, set, ps, 0, plog, get, tkb, 0, get, tks, 0
        .word say, t15, done, tps, set, tps, 100, set, lks, 100, set, tks, 100, set, rkda, 26, set, ps, 340, done, tps, call, first
        .word done, tps, get, tps, 0, get, tks, 0, get, rkda, 0, get, rkcs, 0, set, ps, 0, pause, plog
        .word say, t16, end
t1:     .ascii "reset\0"
t2:     .ascii "traps\0"
t3:     .ascii "what can be written\0"
t4:     .ascii "screen\0"
t5:     .ascii "clock\0"
t6:     .ascii "who is first\0"
t7:     .ascii "PS\0"
t8:     .ascii "disk\0"
t9:     .ascii "check\0"
t10:    .ascii "cannot be\0"
t11:    .ascii "drives\0"
t12:    .ascii "seek\0"
t13:    .ascii "key?\0"
t14:    .ascii "key? key?\0"
t15:    .ascii "reset\0"
t16:    .ascii "end\r\n\0"
        .even
first:  reset
        rts  pc
odd:    mov  1001, r1
        tst  @#1001
        rts  pc
nomem:  mov  #160000, r1
        ccc
        sev
        tst  (r1)+
        mov  r1, r0
        jsr  pc, octal
        rts  pc
nodev:  inc  @#177420
        rts  pc
nodevb: movb @#177500, r1
        rts  pc
jodd:   mov  #jodd1, @sp        ; (the trap comes back to an odd place, so the log's place is mended)
        mov  #jodd2, @#4
        jmp  @#1001
jodd2:  mov  #trapped, @#4
        mov  (sp)+, r0
        jsr  pc, octal
        mov  (sp)+, r0
        jsr  pc, octal
jodd1:  jmp  step
tr10:   .word 7                 ; no such instruction
        rts  pc
tr10a:  jmp  r1
        rts  pc
tr14:   bpt
        rts  pc
tr20:   iot
        rts  pc
tr30:   emt  123
        rts  pc
tr34:   trap 45
        rts  pc
waits:  mov  #100, @#lks
        wait
        rts  pc
ptest:  mov  #357, @#ps
        rts  pc
ptest2: clr  @#ps
        bis  #13, @#ps
        rts  pc
key:    tstb @#tks
        bpl  key
        rts  pc
key2:   cmp  r4, #log
        beq  key2
        rts  pc
key3:   tstb @#tks
        bpl  key3
        rts  pc
        .even
log:    .blkw 40
