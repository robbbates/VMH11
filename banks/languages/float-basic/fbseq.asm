; The ops of fbmath.asm's formulas: FSEQ jumps to them by DISP, so each is a place, and they
; have to be in the lower 8K. fbmath.asm is included near the end of a ROM: this file goes where
; the ROM's places are. Each op does T = T op the constant that the row names (see FSEQ), and
; goes on to the next row.
        PLACE
Q_END:  RET FSEQ
        PLACE
Q_LD:   CALL QARG
        CALL KT
        JMP QNEXT
        PLACE
Q_ST:   CALL QARG
        CALL KS
        JMP QNEXT
        PLACE
Q_MUL:  CALL QARG
        CALL KW
        CALL FMUL       ; T = W x T: the same as T x W, rounded the same
        JMP QNEXT
        PLACE
Q_ADD:  CALL QARG
        CALL KW
        CALL FADD
        JMP QNEXT
        PLACE
Q_RSB:  CALL QARG
        CALL KW
        CALL FADD/FSUB       ; T = W - T
        JMP QNEXT
        PLACE
Q_SUB:  CALL QARG
        CALL KT         ; (W = what T was)
        CALL FADD/FSUB
        JMP QNEXT
        PLACE
Q_RDV:  CALL QARG
        CALL KW
        CALL FDIV       ; T = W / T
        JMP QNEXT
        PLACE
Q_DIV:  CALL QARG
        CALL KT
        CALL FDIV
        JMP QNEXT
