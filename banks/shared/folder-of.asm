; ============================================================
;  Which folder does a file go in? Its ending says so: GAME.BAS goes in BASIC's. The file manager and the editor take this file in, for
;  they are the two that go into every folder. folders.asm has the folders' numbers.
;
;  What the ROM that takes this in must give:
;    cells   FOLDER, the folder that sd.asm goes to. FI, FE, FP and FQ. And SDT
;    FOLDT   90 bytes of RAM in one page, which FOLDERS fills once, at power-on
;    SDNAME  a file's name, with a 0 after it, all in one page
;
;  FOLDT is a row of five bytes for each ending: up to three letters, zeros up to the fourth byte, and then the folder's number. The first
;  twelve have the folders' own names, one for each. The rest are other endings for some of them.
; ============================================================
        MACRO FOLDERS
        AT   FOLDT
        TEXT "TXT\0"
        STI  #F_TXT
        TEXT "B8S\0"
        STI  #F_B8S
        TEXT "BAS\0"
        STI  #F_BAS
        TEXT "LSP\0"
        STI  #F_LSP
        TEXT "FTH\0"
        STI  #F_FTH
        TEXT "PL\0\0"
        STI  #F_PL
        TEXT "Z\0\0\0"
        STI  #F_Z
        TEXT "CH8\0"
        STI  #F_CH8
        TEXT "PTP\0"
        STI  #F_PTP
        TEXT "A1\0\0"
        STI  #F_A1
        TEXT "P\0\0\0"
        STI  #F_P
        TEXT "ST\0\0"
        STI  #F_ST
FOLDTN  = HERE
        TEXT "FS\0\0"
        STI  #F_FTH
        TEXT "FB\0\0"
        STI  #F_FTH
        TEXT "4TH\0"
        STI  #F_FTH
        TEXT "SAV\0"
        STI  #F_Z
        TEXT "ROM\0"
        STI  #F_P               ; (ZX81.ROM)
        TEXT "IM\0\0"
        STI  #F_ST              ; (Smalltalk's images. Not .IMG: on a PC that is a whole card, or a disk)
FOLDTE  = HERE
        ENDM

; ---- FOLDER = the folder that the name at SDNAME goes in. A name with no ending, or one that is not in the table, or .TXT, leaves FOLDER
;      as it is: such a file stays where you are
        LOOSE
FOLDOF: LDM FE
        STI #<SDNAME
FOLDOF1:
        LML FE,#>SDNAME         ; FE goes to behind the dot
        LDA M+
        JZ  FOLDOF9
        STA SDT
        INC FE
        LDA SDT
        XOR #'.'
        JNZ FOLDOF1
        LML FE,#>SDNAME
        LDA M+
        XOR #'Z'                ; a story: Z, and a digit, and maybe a letter
        JNZ FOLDOF2
        LDM FOLDER
        STI #F_Z
        JMP FOLDOF9
FOLDOF2:
        LDM FI
        STI #<FOLDT+5           ; (the first is .TXT, which decides nothing)
; ---- CALL FOLDOF/FOLDIS, with FI at the first row to look at: FOLDER = the folder whose name is the text in SDNAME's page from FE on
FOLDIS: LDA FI
        STA FP
        LDA FE
        STA FQ
FOLDOF4:
        LML FQ,#>SDNAME         ; the two are the same up to and with the 0?
        LDA M+
        STA SDT
        LML FP,#>FOLDT
        XOR M+
        JNZ FOLDOF5
        LDA SDT
        JZ  FOLDOF6
        INC FQ
        INC FP
        JMP FOLDOF4
FOLDOF5:
        LDA #5                  ; no: the next row
        ADDS FI
        XOR #<FOLDTE
        JNZ FOLDIS
        JMP FOLDOF9
FOLDOF6:
        LDA FI
        ADD #4
        LML A,#>FOLDT
        LDA M+
        STA FOLDER
FOLDOF9:
        RET FOLDOF

; ---- FI = the row of FOLDT that has FOLDER's own name
        LOOSE
FOLDAT: LDM FI
        STI #<FOLDT
FOLDAT1:
        LDA FI
        ADD #4
        LML A,#>FOLDT
        LDA M+
        XOR FOLDER
        JZ  FOLDAT2
        LDA #5
        ADDS FI
        JMP FOLDAT1
FOLDAT2:
        RET FOLDAT
