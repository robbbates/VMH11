; ============================================================
;  Power on
; ============================================================
; ---- where things lie while the machine starts: high in the heap, which needs little then
BOOTPG  = $AE00                 ; what only power-on needs of the core
BOOTTAB = $AF00                 ; where the code of each name is: see prolog-names.txt. Then the operators' groups
LIBTEXT = $B000                 ; the names, the operators and the library
PACKED  = $D000                 ; all that, and the core, and more, before it is unpacked
; ---- the symbols that this program names. prolog-names.txt has them, in this order
S_NIL   = SYMS+$00
S_CURLY = SYMS+$08
S_TRUE  = SYMS+$10
S_CUT   = SYMS+$18
S_MINUS = SYMS+$20
S_LT    = SYMS+$28
S_EQ    = SYMS+$30
S_GT    = SYMS+$38
S_EOF   = SYMS+$40
S_SEMI  = SYMS+$48
S_GO    = SYMS+$50
F_DOT   = SYMS+$69
F_CURLY = SYMS+$71
F_AND   = SYMS+$79
F_THEN  = SYMS+$81
F_IF    = SYMS+$89
F_EQ    = SYMS+$91
F_CALL1 = SYMS+$99
BIG     = SYMS+$A1
F_ERR   = SYMS+$A9
F_SUM   = SYMS+$B1
F_TRACE = SYMS+$B9
F_IS    = SYMS+$C1
F_ISS   = SYMS+$169             ; ($is)
F_ADD   = SYMS+$101             ; the functors of sums have a page for themselves

RESET:  LDA #$83        ; UART: 115,200 baud, 8 bits, no parity. (Always store to the
        STA LCR         ;   UART by naming its cell, never with STI or STA M+.)
        STA FCR         ; $83 is right here too: FIFOs on, and flow control at 8 characters
        LDA #4          ; (7,372,800 Hz / 16 / 4 = 115,200)
        STA RBR
        LDA #0
        STA DLM
        LDA #$03        ; 8 bits, no parity, and the speed switch off
        STA LCR
        LDA #$22        ; flow control on: the UART works RTS and minds CTS by itself. With 8
        STA MCR         ;   characters waiting it tells the terminal to stop
        INCLUDE ../../shared/clean.asm  ; a clean screen

; ROM cannot be read as data, so everything that is not code is stored into RAM here. All of it is packed: see SQUEEZE in tools/asm.py, and UNPACK below
        SQUEEZE PACKED
        AT   MSGS+16            ; (SPACE may write into the first 16)
M_HELLO = HERE
        TEXT "VMH11 Prolog\r\n\0"
M_ASK   = HERE                  ; three prompts, of four bytes each
        TEXT "?- \0"
        TEXT "|: \0"
        TEXT "|  \0"
M_PL    = HERE
        TEXT ".PL"
M_BS    = HERE
        STI  #8
        STI  #' '
        STI  #8
        STI  #0
M_FULL  = HERE
        TEXT "memory is full\r\n\0"
M_BREAK = HERE
        TEXT "stopped\r\n\0"
ESCS    = HERE                  ; what stands after \ in quotes, and the character that is meant
        STI  #'n'
        STI  #10
        STI  #'t'
        STI  #9
        STI  #'r'
        STI  #13
        STI  #'b'
        STI  #8
        STI  #'a'
        STI  #7
        STI  #'f'
        STI  #12
        STI  #'e'
        STI  #27
        STI  #0
LOWS    = HERE                  ; the lowest bit, the lowest two ...: see MAPAT
        BYTES 1,3,7,15,31,63,127,255
; ---- the sums: the place for each functor of their page
SUMS    = HERE
        STI  #@O_ADD
        STI  #@O_SUB
        STI  #@O_MUL
        STI  #@O_DIV
        STI  #@O_DIV
        STI  #@O_MOD
        STI  #@O_REM
        STI  #@O_NEG
        STI  #@O_ABS
        STI  #@O_AND
        STI  #0                 ; (the others of that page)
        STI  #0
        STI  #0
        STI  #0
        STI  #0
        STI  #0
        STI  #0
        STI  #0
        STI  #0
        STI  #0
        STI  #0
        STI  #0                 
        STI  #0
        STI  #0
        STI  #0
        STI  #0
        STI  #0
        STI  #0
        STI  #0
        STI  #0
        STI  #0
        STI  #0
; ---- [] comes first, and copies what a name with no code has from itself: see FINDFN
        AT   S_NIL+5
        STI  #@P_UNDEF
        STI  #0
        STI  #0

        INCLUDE prolog-core.asm
        INCLUDE prolog-library.asm
; ---- the chains of names are empty, and so is the table of operators
        AT   HASHES
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        AT   OPS
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        AT   LBUF+255           ; (what is typed always ends with a 0)
        STI  #0
        AT   CORE-256           ; one free page of blocks to begin with
        STI  #0
        STI  #FREE_
; ---- what kind of character each is
        AT   CLASS
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        BYTES 0,5,5,4,4,5,4,5,5,5,4,4,5,4,4,4
        BYTES 3,3,3,3,3,3,3,3,3,3,4,5,4,4,4,4
        BYTES 4,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2
        BYTES 2,2,2,2,2,2,2,2,2,2,2,5,4,5,4,2
        BYTES 5,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1
        BYTES 1,1,1,1,1,1,1,1,1,1,1,5,5,5,4,0
        ENDS
        INCLUDE prolog-unpack.asm

; ---- Cells that have to hold something
        LDM  COL
        STI  #0
        LDM  ZERO
        STI  #0
        STI  #0
        LDM  KHEAD
        STI  #0
        STI  #0
        LDM  LINE
        STI  #1
        STI  #0
        LDM  DBAT
        STI  #0
        STI  #DBTOP-1           ; (DBPAGE)
        STI  #<SYMS             ; (SYMEND)
        STI  #>SYMS
        STI  #0                 ; (GONE)
        STI  #DBTOP-1           ; (DBLOW)
; ---- the rest is in the core: the names become symbols, and the library is read
        INTO K_BOOT
