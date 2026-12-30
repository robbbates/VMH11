; The smallest PDP-11 program there is a use for: one line on the console, and stop. It is the first sector of a disk.
start:  mov  #1000, sp
        mov  #text, r1
next:   movb (r1)+, r0
        beq  done
wait:   tstb @#177564           ; can the console take one?
        bpl  wait
        movb r0, @#177566
        br   next
done:   halt
text:   .ascii "A PDP-11 on eleven chips\r\n"
        .byte 0
