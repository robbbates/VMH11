; ============================================================
;  Which folder does a file go in? Its ending says so: GAME.BAS goes in BASIC's. The file manager and the editor take this file in, for
;  they are the two that go into every folder. folders.asm has the folders' numbers.
;
;  What the ROM that takes this in must give:
;    cells   FOLDER, the folder that sd.asm goes to. FI, FE, FP and FQ. And SDT
;    FOLDT   125 bytes of RAM in one page, which FOLDERS fills once, at power-on
;    SDNAME  a file's name, with a 0 after it, all in one page
;  And a ROM whose menus have a list of the folders (menu.asm) takes the macros FOLDERLINES, FOLDERFIND, FOLDERROW and FOLDERPICK
;
;  FOLDT is a row of five bytes for each ending: up to three letters, zeros up to the fourth byte, and then the folder's number. The first
;  FOLDERN have the folders' own names, one for each. The rest are other endings for some of them.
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
        TEXT "C\0\0\0"
        STI  #F_C
        TEXT "PET\0"
        STI  #F_PET
        TEXT "ELF\0"
        STI  #F_ELF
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
        TEXT "PRG\0"
        STI  #F_PET             ; (what a PET calls a program)
        TEXT "RV\0\0"
        STI  #F_C               ; (what rvcc.py makes of a C program)
        TEXT "H\0\0\0"
        STI  #F_C
        TEXT "ST2\0"
        STI  #F_ELF             ; (a game for the Studio II)
FOLDTE  = HERE
        ENDM
FOLDERN = 15                    ; so many folders
; ---- a menu's lines, one for each folder, in the order of FOLDT: its letter, its name, at least two blanks, and how its files end. Each does $A0 and more: that is the
;      folder's place in FOLDT
        MACRO FOLDERLINES
FOLDLN  = HERE
        MENULINE "TTexts and others  .TXT",$A0
        MENULINE "8B8Script          .B8S",$A1
        MENULINE "BBASIC             .BAS",$A2
        MENULINE "LLisp              .LSP",$A3
        MENULINE "FForth             .FTH",$A4
        MENULINE "PProlog            .PL",$A5
        MENULINE "ZZork and others   .Z3",$A6
        MENULINE "CCHIP-8 games      .CH8",$A7
        MENULINE "KKIM-1 tapes       .PTP",$A8
        MENULINE "AApple 1           .A1",$A9
        MENULINE "XZX81              .P",$AA
        MENULINE "SSmalltalk         .ST",$AB
        MENULINE "RC for the RISC-V  .C",$AC
        MENULINE "MCommodore PET     .PRG",$AD
        MENULINE "ECOSMAC ELF        .ELF",$AE
        STI #0
        ENDM
; ---- P = just before the name of FOLDER in those lines, for NXA PL to go through. (A line ends with its code, which has bit 7 on)
        MACRO FOLDERFIND
        CALL FOLDAT
        STC PL,#<FOLDLN-1,#>FOLDLN-1
FOLDF1: LDA FI
        XOR #<FOLDT
        JZ  FOLDF3
        LDA FI
        SUB #5
        STA FI
FOLDF2: NXA PL                  ; past a line
        JNN FOLDF2
        JMP FOLDF1
FOLDF3: NXA PL                  ; past the letter
        ENDM
; ---- MLIN = FOLDER's line in that menu. It was 0. (FOLDT has five bytes for each)
        MACRO FOLDERROW
        CALL FOLDAT
        LDA FI
        SUB #<FOLDT
        STA FI
FOLDR1: LDA FI
        JZ  FOLDR2
        SUB #5
        STA FI
        INC MLIN
        JMP FOLDR1
FOLDR2:
        ENDM
; ---- FI = the row of FOLDT for the line with the code MKEY, $A0 and more
        MACRO FOLDERPICK
        LDA MKEY
        SUB #$A0
        STA FI
        ADD FI
        ADD FI
        ADD FI
        ADD FI
        ADD #<FOLDT
        STA FI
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
