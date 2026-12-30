; ============================================================
;  A list of the card's files, but only of one kind: B8Script lists what ends in .B8S, BASIC .BAS and Lisp .LSP. Five names
;  stand beside each other, 16 characters for each, so 110 fit on a screen. The file manager in ROM bank 24 lists them all.
; ============================================================
; ---- Look for the dot in the name of the directory's entry at DOFF. With no dot, go to \1. An entry that is free starts with a 0, and that
;      is what a name ends with: so it has no dot, and goes to \1 too
        MACRO DOT
        LML DOFF,#>SDBUF
\1D:    LDA M+                  ; (each LDA M+ takes the next letter)
        JZ  \1
        XOR #'.'
        JNZ \1D
        ENDM
; ---- Is the next letter \2? If not, go to \1
        MACRO THEN
        LDA M+
        XOR \2
        JNZ \1
        ENDM
