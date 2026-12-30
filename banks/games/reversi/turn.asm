; ============================================================
;  What to do when a square changes. Made by tools/build_reversi.py, and taken in by reversi.asm.
;
;  THE NUMBER OF A SQUARE IS THE ADDRESS OF ITS CODE. DISP jumps by one byte of RAM: that byte is the low half of
;  the address, and its last five bits are the page. STK holds the squares that are to be turned, and so
;  "DISP" with MAR on STK goes straight to the code of the square itself. d3 is $34, and its code is at $1434.
;
;  Each piece adds to the rows that go through its square what the square counts there. The four or fewer additions
;  need no loop and no table, for the piece is only ever for this one square. Then it puts the disc on BOARD.
;  D1 to D81 and COL were set before (TURN), so the same code turns a disc to X, to O, and back again.
; ============================================================
        PLACE $11               ; a1
SQ11:
        LDA D1
        ADDS R1
        LDA D1
        ADDS C1
        LDA D1
        ADDS A0
        LDA COL
        LML #$11,#BOARD
        STA M+
        JMP TURNED
        PLACE $12               ; b1
SQ12:
        LDA D3
        ADDS R1
        LDA D1
        ADDS C2
        LDA D1
        ADDS B1
        LDA COL
        LML #$12,#BOARD
        STA M+
        JMP TURNED
        PLACE $13               ; c1
SQ13:
        LDA D9
        ADDS R1
        LDA D1
        ADDS C3
        LDA D1
        ADDS B2
        LDA D1
        ADDS W5
        LDA COL
        LML #$13,#BOARD
        STA M+
        JMP TURNED
        PLACE $14               ; d1
SQ14:
        LDA D27
        ADDS R1
        LDA D1
        ADDS C4
        LDA D1
        ADDS B3
        LDA D1
        ADDS W4
        LDA COL
        LML #$14,#BOARD
        STA M+
        JMP TURNED
        PLACE $15               ; e1
SQ15:
        LDA D81
        ADDS R1
        LDA D1
        ADDS C5
        LDA D1
        ADDS B4
        LDA D1
        ADDS W3
        LDA COL
        LML #$15,#BOARD
        STA M+
        JMP TURNED
        PLACE $16               ; f1
SQ16:
        LDA D1
        ADDS R1+1
        LDA D1
        ADDS C6
        LDA D1
        ADDS B5
        LDA D1
        ADDS W2
        LDA COL
        LML #$16,#BOARD
        STA M+
        JMP TURNED
        PLACE $17               ; g1
SQ17:
        LDA D3
        ADDS R1+1
        LDA D1
        ADDS C7
        LDA D1
        ADDS W1
        LDA COL
        LML #$17,#BOARD
        STA M+
        JMP TURNED
        PLACE $18               ; h1
SQ18:
        LDA D9
        ADDS R1+1
        LDA D1
        ADDS C8
        LDA D1
        ADDS Q0
        LDA COL
        LML #$18,#BOARD
        STA M+
        JMP TURNED
        PLACE $21               ; a2
SQ21:
        LDA D1
        ADDS R2
        LDA D3
        ADDS C1
        LDA D1
        ADDS A1
        LDA COL
        LML #$21,#BOARD
        STA M+
        JMP TURNED
        PLACE $22               ; b2
SQ22:
        LDA D3
        ADDS R2
        LDA D3
        ADDS C2
        LDA D3
        ADDS A0
        LDA D3
        ADDS W5
        LDA COL
        LML #$22,#BOARD
        STA M+
        JMP TURNED
        PLACE $23               ; c2
SQ23:
        LDA D9
        ADDS R2
        LDA D3
        ADDS C3
        LDA D3
        ADDS B1
        LDA D3
        ADDS W4
        LDA COL
        LML #$23,#BOARD
        STA M+
        JMP TURNED
        PLACE $24               ; d2
SQ24:
        LDA D27
        ADDS R2
        LDA D3
        ADDS C4
        LDA D3
        ADDS B2
        LDA D3
        ADDS W3
        LDA COL
        LML #$24,#BOARD
        STA M+
        JMP TURNED
        PLACE $25               ; e2
SQ25:
        LDA D81
        ADDS R2
        LDA D3
        ADDS C5
        LDA D3
        ADDS B3
        LDA D3
        ADDS W2
        LDA COL
        LML #$25,#BOARD
        STA M+
        JMP TURNED
        PLACE $26               ; f2
SQ26:
        LDA D1
        ADDS R2+1
        LDA D3
        ADDS C6
        LDA D3
        ADDS B4
        LDA D3
        ADDS W1
        LDA COL
        LML #$26,#BOARD
        STA M+
        JMP TURNED
        PLACE $27               ; g2
SQ27:
        LDA D3
        ADDS R2+1
        LDA D3
        ADDS C7
        LDA D3
        ADDS B5
        LDA D3
        ADDS Q0
        LDA COL
        LML #$27,#BOARD
        STA M+
        JMP TURNED
        PLACE $28               ; h2
SQ28:
        LDA D9
        ADDS R2+1
        LDA D3
        ADDS C8
        LDA D1
        ADDS Q1
        LDA COL
        LML #$28,#BOARD
        STA M+
        JMP TURNED
        PLACE $31               ; a3
SQ31:
        LDA D1
        ADDS R3
        LDA D9
        ADDS C1
        LDA D1
        ADDS A2
        LDA D9
        ADDS W5
        LDA COL
        LML #$31,#BOARD
        STA M+
        JMP TURNED
        PLACE $32               ; b3
SQ32:
        LDA D3
        ADDS R3
        LDA D9
        ADDS C2
        LDA D3
        ADDS A1
        LDA D9
        ADDS W4
        LDA COL
        LML #$32,#BOARD
        STA M+
        JMP TURNED
        PLACE $33               ; c3
SQ33:
        LDA D9
        ADDS R3
        LDA D9
        ADDS C3
        LDA D9
        ADDS A0
        LDA D9
        ADDS W3
        LDA COL
        LML #$33,#BOARD
        STA M+
        JMP TURNED
        PLACE $34               ; d3
SQ34:
        LDA D27
        ADDS R3
        LDA D9
        ADDS C4
        LDA D9
        ADDS B1
        LDA D9
        ADDS W2
        LDA COL
        LML #$34,#BOARD
        STA M+
        JMP TURNED
        PLACE $35               ; e3
SQ35:
        LDA D81
        ADDS R3
        LDA D9
        ADDS C5
        LDA D9
        ADDS B2
        LDA D9
        ADDS W1
        LDA COL
        LML #$35,#BOARD
        STA M+
        JMP TURNED
        PLACE $36               ; f3
SQ36:
        LDA D1
        ADDS R3+1
        LDA D9
        ADDS C6
        LDA D9
        ADDS B3
        LDA D9
        ADDS Q0
        LDA COL
        LML #$36,#BOARD
        STA M+
        JMP TURNED
        PLACE $37               ; g3
SQ37:
        LDA D3
        ADDS R3+1
        LDA D9
        ADDS C7
        LDA D9
        ADDS B4
        LDA D3
        ADDS Q1
        LDA COL
        LML #$37,#BOARD
        STA M+
        JMP TURNED
        PLACE $38               ; h3
SQ38:
        LDA D9
        ADDS R3+1
        LDA D9
        ADDS C8
        LDA D9
        ADDS B5
        LDA D1
        ADDS Q2
        LDA COL
        LML #$38,#BOARD
        STA M+
        JMP TURNED
        PLACE $41               ; a4
SQ41:
        LDA D1
        ADDS R4
        LDA D27
        ADDS C1
        LDA D1
        ADDS A3
        LDA D27
        ADDS W4
        LDA COL
        LML #$41,#BOARD
        STA M+
        JMP TURNED
        PLACE $42               ; b4
SQ42:
        LDA D3
        ADDS R4
        LDA D27
        ADDS C2
        LDA D3
        ADDS A2
        LDA D27
        ADDS W3
        LDA COL
        LML #$42,#BOARD
        STA M+
        JMP TURNED
        PLACE $43               ; c4
SQ43:
        LDA D9
        ADDS R4
        LDA D27
        ADDS C3
        LDA D9
        ADDS A1
        LDA D27
        ADDS W2
        LDA COL
        LML #$43,#BOARD
        STA M+
        JMP TURNED
        PLACE $44               ; d4
SQ44:
        LDA D27
        ADDS R4
        LDA D27
        ADDS C4
        LDA D27
        ADDS A0
        LDA D27
        ADDS W1
        LDA COL
        LML #$44,#BOARD
        STA M+
        JMP TURNED
        PLACE $45               ; e4
SQ45:
        LDA D81
        ADDS R4
        LDA D27
        ADDS C5
        LDA D27
        ADDS B1
        LDA D27
        ADDS Q0
        LDA COL
        LML #$45,#BOARD
        STA M+
        JMP TURNED
        PLACE $46               ; f4
SQ46:
        LDA D1
        ADDS R4+1
        LDA D27
        ADDS C6
        LDA D27
        ADDS B2
        LDA D9
        ADDS Q1
        LDA COL
        LML #$46,#BOARD
        STA M+
        JMP TURNED
        PLACE $47               ; g4
SQ47:
        LDA D3
        ADDS R4+1
        LDA D27
        ADDS C7
        LDA D27
        ADDS B3
        LDA D3
        ADDS Q2
        LDA COL
        LML #$47,#BOARD
        STA M+
        JMP TURNED
        PLACE $48               ; h4
SQ48:
        LDA D9
        ADDS R4+1
        LDA D27
        ADDS C8
        LDA D27
        ADDS B4
        LDA D1
        ADDS Q3
        LDA COL
        LML #$48,#BOARD
        STA M+
        JMP TURNED
        PLACE $51               ; a5
SQ51:
        LDA D1
        ADDS R5
        LDA D81
        ADDS C1
        LDA D1
        ADDS A4
        LDA D81
        ADDS W3
        LDA COL
        LML #$51,#BOARD
        STA M+
        JMP TURNED
        PLACE $52               ; b5
SQ52:
        LDA D3
        ADDS R5
        LDA D81
        ADDS C2
        LDA D3
        ADDS A3
        LDA D81
        ADDS W2
        LDA COL
        LML #$52,#BOARD
        STA M+
        JMP TURNED
        PLACE $53               ; c5
SQ53:
        LDA D9
        ADDS R5
        LDA D81
        ADDS C3
        LDA D9
        ADDS A2
        LDA D81
        ADDS W1
        LDA COL
        LML #$53,#BOARD
        STA M+
        JMP TURNED
        PLACE $54               ; d5
SQ54:
        LDA D27
        ADDS R5
        LDA D81
        ADDS C4
        LDA D27
        ADDS A1
        LDA D81
        ADDS Q0
        LDA COL
        LML #$54,#BOARD
        STA M+
        JMP TURNED
        PLACE $55               ; e5
SQ55:
        LDA D81
        ADDS R5
        LDA D81
        ADDS C5
        LDA D81
        ADDS A0
        LDA D27
        ADDS Q1
        LDA COL
        LML #$55,#BOARD
        STA M+
        JMP TURNED
        PLACE $56               ; f5
SQ56:
        LDA D1
        ADDS R5+1
        LDA D81
        ADDS C6
        LDA D81
        ADDS B1
        LDA D9
        ADDS Q2
        LDA COL
        LML #$56,#BOARD
        STA M+
        JMP TURNED
        PLACE $57               ; g5
SQ57:
        LDA D3
        ADDS R5+1
        LDA D81
        ADDS C7
        LDA D81
        ADDS B2
        LDA D3
        ADDS Q3
        LDA COL
        LML #$57,#BOARD
        STA M+
        JMP TURNED
        PLACE $58               ; h5
SQ58:
        LDA D9
        ADDS R5+1
        LDA D81
        ADDS C8
        LDA D81
        ADDS B3
        LDA D1
        ADDS Q4
        LDA COL
        LML #$58,#BOARD
        STA M+
        JMP TURNED
        PLACE $61               ; a6
SQ61:
        LDA D1
        ADDS R6
        LDA D1
        ADDS C1+1
        LDA D1
        ADDS A5
        LDA D1
        ADDS W2+1
        LDA COL
        LML #$61,#BOARD
        STA M+
        JMP TURNED
        PLACE $62               ; b6
SQ62:
        LDA D3
        ADDS R6
        LDA D1
        ADDS C2+1
        LDA D3
        ADDS A4
        LDA D1
        ADDS W1+1
        LDA COL
        LML #$62,#BOARD
        STA M+
        JMP TURNED
        PLACE $63               ; c6
SQ63:
        LDA D9
        ADDS R6
        LDA D1
        ADDS C3+1
        LDA D9
        ADDS A3
        LDA D1
        ADDS Q0+1
        LDA COL
        LML #$63,#BOARD
        STA M+
        JMP TURNED
        PLACE $64               ; d6
SQ64:
        LDA D27
        ADDS R6
        LDA D1
        ADDS C4+1
        LDA D27
        ADDS A2
        LDA D81
        ADDS Q1
        LDA COL
        LML #$64,#BOARD
        STA M+
        JMP TURNED
        PLACE $65               ; e6
SQ65:
        LDA D81
        ADDS R6
        LDA D1
        ADDS C5+1
        LDA D81
        ADDS A1
        LDA D27
        ADDS Q2
        LDA COL
        LML #$65,#BOARD
        STA M+
        JMP TURNED
        PLACE $66               ; f6
SQ66:
        LDA D1
        ADDS R6+1
        LDA D1
        ADDS C6+1
        LDA D1
        ADDS A0+1
        LDA D9
        ADDS Q3
        LDA COL
        LML #$66,#BOARD
        STA M+
        JMP TURNED
        PLACE $67               ; g6
SQ67:
        LDA D3
        ADDS R6+1
        LDA D1
        ADDS C7+1
        LDA D1
        ADDS B1+1
        LDA D3
        ADDS Q4
        LDA COL
        LML #$67,#BOARD
        STA M+
        JMP TURNED
        PLACE $68               ; h6
SQ68:
        LDA D9
        ADDS R6+1
        LDA D1
        ADDS C8+1
        LDA D1
        ADDS B2+1
        LDA D1
        ADDS Q5
        LDA COL
        LML #$68,#BOARD
        STA M+
        JMP TURNED
        PLACE $71               ; a7
SQ71:
        LDA D1
        ADDS R7
        LDA D3
        ADDS C1+1
        LDA D3
        ADDS W1+1
        LDA COL
        LML #$71,#BOARD
        STA M+
        JMP TURNED
        PLACE $72               ; b7
SQ72:
        LDA D3
        ADDS R7
        LDA D3
        ADDS C2+1
        LDA D3
        ADDS A5
        LDA D3
        ADDS Q0+1
        LDA COL
        LML #$72,#BOARD
        STA M+
        JMP TURNED
        PLACE $73               ; c7
SQ73:
        LDA D9
        ADDS R7
        LDA D3
        ADDS C3+1
        LDA D9
        ADDS A4
        LDA D1
        ADDS Q1+1
        LDA COL
        LML #$73,#BOARD
        STA M+
        JMP TURNED
        PLACE $74               ; d7
SQ74:
        LDA D27
        ADDS R7
        LDA D3
        ADDS C4+1
        LDA D27
        ADDS A3
        LDA D81
        ADDS Q2
        LDA COL
        LML #$74,#BOARD
        STA M+
        JMP TURNED
        PLACE $75               ; e7
SQ75:
        LDA D81
        ADDS R7
        LDA D3
        ADDS C5+1
        LDA D81
        ADDS A2
        LDA D27
        ADDS Q3
        LDA COL
        LML #$75,#BOARD
        STA M+
        JMP TURNED
        PLACE $76               ; f7
SQ76:
        LDA D1
        ADDS R7+1
        LDA D3
        ADDS C6+1
        LDA D1
        ADDS A1+1
        LDA D9
        ADDS Q4
        LDA COL
        LML #$76,#BOARD
        STA M+
        JMP TURNED
        PLACE $77               ; g7
SQ77:
        LDA D3
        ADDS R7+1
        LDA D3
        ADDS C7+1
        LDA D3
        ADDS A0+1
        LDA D3
        ADDS Q5
        LDA COL
        LML #$77,#BOARD
        STA M+
        JMP TURNED
        PLACE $78               ; h7
SQ78:
        LDA D9
        ADDS R7+1
        LDA D3
        ADDS C8+1
        LDA D3
        ADDS B1+1
        LDA COL
        LML #$78,#BOARD
        STA M+
        JMP TURNED
        PLACE $81               ; a8
SQ81:
        LDA D1
        ADDS R8
        LDA D9
        ADDS C1+1
        LDA D9
        ADDS Q0+1
        LDA COL
        LML #$81,#BOARD
        STA M+
        JMP TURNED
        PLACE $82               ; b8
SQ82:
        LDA D3
        ADDS R8
        LDA D9
        ADDS C2+1
        LDA D3
        ADDS Q1+1
        LDA COL
        LML #$82,#BOARD
        STA M+
        JMP TURNED
        PLACE $83               ; c8
SQ83:
        LDA D9
        ADDS R8
        LDA D9
        ADDS C3+1
        LDA D9
        ADDS A5
        LDA D1
        ADDS Q2+1
        LDA COL
        LML #$83,#BOARD
        STA M+
        JMP TURNED
        PLACE $84               ; d8
SQ84:
        LDA D27
        ADDS R8
        LDA D9
        ADDS C4+1
        LDA D27
        ADDS A4
        LDA D81
        ADDS Q3
        LDA COL
        LML #$84,#BOARD
        STA M+
        JMP TURNED
        PLACE $85               ; e8
SQ85:
        LDA D81
        ADDS R8
        LDA D9
        ADDS C5+1
        LDA D81
        ADDS A3
        LDA D27
        ADDS Q4
        LDA COL
        LML #$85,#BOARD
        STA M+
        JMP TURNED
        PLACE $86               ; f8
SQ86:
        LDA D1
        ADDS R8+1
        LDA D9
        ADDS C6+1
        LDA D1
        ADDS A2+1
        LDA D9
        ADDS Q5
        LDA COL
        LML #$86,#BOARD
        STA M+
        JMP TURNED
        PLACE $87               ; g8
SQ87:
        LDA D3
        ADDS R8+1
        LDA D9
        ADDS C7+1
        LDA D3
        ADDS A1+1
        LDA COL
        LML #$87,#BOARD
        STA M+
        JMP TURNED
        PLACE $88               ; h8
SQ88:
        LDA D9
        ADDS R8+1
        LDA D9
        ADDS C8+1
        LDA D9
        ADDS A0+1
        LDA COL
        LML #$88,#BOARD
        STA M+
        JMP TURNED
