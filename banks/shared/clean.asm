; ============================================================
;  A clean screen. Every ROM takes this file in as soon as its UART is set up, and before it looks for the card: INCLUDE clean.asm.
;
;  The last ROM may have been stopped anywhere, by RESET, so nobody has put the terminal back. Its letters may be dark, its cursor off, only a
;  part of the screen may scroll (Zork), or it may show blocks for letters (CHIP-8, the ZX81). ESC c undoes all of that. It is the VT100's "be as
;  you were when you were switched on": plain letters, the cursor on, the whole screen scrolls, nothing on it, and the cursor at the top left.
;  What the last ROM was in the middle of saying is forgotten too: on a VT100 an Escape ends any command that was cut off, and begins its own.
;
;  8 bytes and 10 steps. It needs no RAM and no wait: the UART has just been told to use its FIFOs, and there is room for 16. A is spent.
;  tools/test_clean.js holds that every ROM bank begins with it. tools/model.c takes it off again, so that no other test has to know about it
; ============================================================
        LDA #27                 ; Escape
        STA RBR
        LDA #'c'
        STA RBR
