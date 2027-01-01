; ============================================================
;  The buttons: a line for each. What the screen shows and what the keys do both come from here
; ============================================================
;
;       BUTTON "sin:asin",  $11,3,'s','S',@K_FUN,O_SIN,O_ASIN
;               |   |        ||  | |   |   |      |     what its upper name does,
;               |   |        ||  | |   |   |      and what it does, for that routine. (1: the routine needs to know nothing)
;               |   |        ||  | |   |   the routine that does it: keys.asm
;               |   |        ||  | |   the key of the upper name. NOKEY: there is none
;               |   |        ||  | its key. It is shown beside the button, if it isn't the name itself
;               |   |        ||  the layouts that have it: 1 with parentheses, 2 RPN, 4 PRO. 7 is all of them
;               |   |        |its column: 0 to 5 are at the left, 6 to A at the right. Each is 7 wide
;               |   |        its row, 1 to 5. (Not 0 to 4, for a 0 ends the table)
;               |   its upper name, if it has one
;               its name
;
; To move a button, change its place. To give it another key, change that. Nothing else has to know.
; (Two are special: the one with the key Enter is three columns wide, and the digits that PRO's base doesn't have are not dark.)
        MACRO BUTTON
        BYTES \2
        TEXT \1
        STI #0
        ENDM

        AT   BUTTS
; ---- with parentheses and in RPN: the left side
        BUTTON "hyp",$10,3,'h',NOKEY,@K_HYP,1,1
        BUTTON "sin:asin",$11,3,'s','S',@K_FUN,O_SIN,O_ASIN
        BUTTON "cos:acos",$12,3,'c','C',@K_FUN,O_COS,O_ACOS
        BUTTON "tan:atan",$13,3,'t','T',@K_FUN,O_TAN,O_ATAN
        BUTTON "DRG",$14,3,'d',NOKEY,@K_DRG,1,1
        BUTTON "DMS",$15,3,'D',NOKEY,@K_NOW,O_DMS,1
        BUTTON "sqrt:root",$20,3,'r','R',@K_ROOT,O_SQRT,O_ROOT
        BUTTON "x^y",$21,3,'^',NOKEY,@K_TWO,O_POW,1
        BUTTON "1/x",$22,3,'f',NOKEY,@K_NOW,O_REC,1
        BUTTON "log:10^x",$23,3,'g','G',@K_FUN,O_LOG,O_TEN
        BUTTON "ln:e^x",$24,3,'b','B',@K_FUN,O_LN,O_EXP
        BUTTON "pi:e",$25,3,'q','Q',@K_CON,C_PI,C_E
        BUTTON "x^2",$30,3,'@',NOKEY,@K_NOW,O_SQR,1
        BUTTON "x^3",$31,3,'#',NOKEY,@K_NOW,O_CUB,1
        BUTTON "cbrt",$32,3,'&',NOKEY,@K_FUN,O_CBRT,1
        BUTTON "x!",$33,3,'!',NOKEY,@K_NOW,O_FACT,1
        BUTTON "nPr:nCr",$34,3,'w','W',@K_TWO,O_NPR,O_NCR
        BUTTON "|x|",$35,3,124,NOKEY,@K_FUN,O_ABS,1
        BUTTON "%",$40,3,'%',NOKEY,@K_NOW,O_PCT,1
        BUTTON "chg%",$41,3,'$',NOKEY,@K_TWO,O_CHG,1
        BUTTON ">P:>R",$42,3,'z','Z',@K_TWO,O_TOP,O_TOR
        BUTTON "Rnd:RAN",$43,3,'y','Y',@K_NOW,O_RND,O_RAN
        BUTTON "Ans",$44,1,'a',NOKEY,@K_CON,C_ANS,1
        BUTTON "LASTx",$44,2,'a',NOKEY,@K_CON,C_LAST,1
        BUTTON "MODE",$45,3,'E',NOKEY,@K_MODE,1,1
        BUTTON "STO",$50,7,'[',NOKEY,@K_MEM,1,1
        BUTTON "RCL",$51,7,']',NOKEY,@K_CON,C_MEM,1
        BUTTON "M+",$52,7,'{',NOKEY,@K_MEM,2,1
        BUTTON "M-",$53,7,'}',NOKEY,@K_MEM,3,1
        BUTTON "RPN",$54,1,'~',NOKEY,@K_RPN,1,1
        BUTTON "( )",$54,2,'~',NOKEY,@K_RPN,1,1
        BUTTON "PRO",$55,3,96,NOKEY,@K_PRO,1,1
; ---- PRO: the left side
        BUTTON "HEX",$10,4,'h',NOKEY,@K_BASE,16,1
        BUTTON "DEC",$11,4,'t',NOKEY,@K_BASE,10,1
        BUTTON "OCT",$12,4,'g',NOKEY,@K_BASE,8,1
        BUTTON "BIN",$13,4,'y',NOKEY,@K_BASE,2,1
        BUTTON "BITS",$14,4,'w',NOKEY,@K_BITS,1,1
        BUTTON "S/U",$15,4,'s',NOKEY,@K_SIGNS,1,1
        BUTTON "AND",$20,4,'&',NOKEY,@K_TWO,O_AND,1
        BUTTON "OR",$21,4,124,NOKEY,@K_TWO,O_OR,1
        BUTTON "XOR",$22,4,'^',NOKEY,@K_TWO,O_XOR,1
        BUTTON "NOT",$23,4,'~',NOKEY,@K_NOW,O_NOT,1
        BUTTON "NEG",$24,4,'n',NOKEY,@K_NOW,O_NEG,1
        BUTTON "mod",$25,4,'?',NOKEY,@K_TWO,O_MOD,1
        BUTTON "SHL",$30,4,44,NOKEY,@K_NOW,O_SHL,1
        BUTTON "SHR",$31,4,'.',NOKEY,@K_NOW,O_SHR,1
        BUTTON "ROL",$32,4,'<',NOKEY,@K_NOW,O_ROL,1
        BUTTON "ROR",$33,4,'>',NOKEY,@K_NOW,O_ROR,1
        BUTTON "A",$40,4,'A','a',@K_DIG,'A','A'
        BUTTON "B",$41,4,'B','b',@K_DIG,'B','B'
        BUTTON "C",$42,4,'C','c',@K_DIG,'C','C'
        BUTTON "D",$43,4,'D','d',@K_DIG,'D','D'
        BUTTON "E",$44,4,'E','e',@K_DIG,'E','E'
        BUTTON "F",$45,4,'F','f',@K_DIG,'F','F'
        BUTTON "SCI",$55,4,96,NOKEY,@K_PRO,1,1
; ---- the right side. The upper name of a digit is another key for it, as on a laptop's number pad
        BUTTON "7",$16,7,'7',NOKEY,@K_DIG,'7',1
        BUTTON "8",$17,7,'8',NOKEY,@K_DIG,'8',1
        BUTTON "9",$18,7,'9',NOKEY,@K_DIG,'9',1
        BUTTON "/",$19,7,'/',NOKEY,@K_TWO,O_DIV,1
        BUTTON "CLR",$1A,7,ESCK,NOKEY,@K_CLR,1,1
        BUTTON "4:u",$26,7,'4','u',@K_DIG,'4','4'
        BUTTON "5:i",$27,7,'5','i',@K_DIG,'5','5'
        BUTTON "6:o",$28,7,'6','o',@K_DIG,'6','6'
        BUTTON "*",$29,7,'p','*',@K_TWO,O_MUL,O_MUL
        BUTTON "<--",$2A,5,BSK,NOKEY,@K_BS,1,1
        BUTTON "<--:DROP",$2A,2,BSK,NOKEY,@K_BS,1,1
        BUTTON "1:j",$36,7,'1','j',@K_DIG,'1','1'
        BUTTON "2:k",$37,7,'2','k',@K_DIG,'2','2'
        BUTTON "3:l",$38,7,'3','l',@K_DIG,'3','3'
        BUTTON "-",$39,7,59,'-',@K_TWO,O_SUB,O_SUB
        BUTTON "(",$3A,5,'(',NOKEY,@K_OPEN,1,1
        BUTTON "Rdn:Rup",$3A,2,'v','V',@K_ROLL,1,2
        BUTTON "0:m",$46,7,'0','m',@K_DIG,'0','0'
        BUTTON ".",$47,3,'.',NOKEY,@K_POINT,1,1
        BUTTON "EXP",$48,3,'e',NOKEY,@K_EXP,1,1
        BUTTON "+",$49,7,'=','+',@K_TWO,O_ADD,O_ADD
        BUTTON ")",$4A,5,')',NOKEY,@K_CLOSE,1,1
        BUTTON "x<>y",$4A,2,'x',NOKEY,@K_SWAP,1,1
        BUTTON "+/-",$56,3,'n',NOKEY,@K_SIGN,1,1
        BUTTON "mod",$57,3,'?',NOKEY,@K_TWO,O_MOD,1
        BUTTON "=",$58,5,CRK,NOKEY,@K_ENTER,1,1
        BUTTON "ENTER",$58,2,CRK,NOKEY,@K_ENTER,1,1
        STI #0
