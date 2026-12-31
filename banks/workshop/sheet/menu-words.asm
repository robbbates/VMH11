; ============================================================
;  What is in the menus. banks/shared/menu.asm says how this is made. A number below 32 is the Ctrl key that does the same, and it is shown beside the line. A letter is what does the
;  same behind /, with bit 7 on: see T_M in names.asm
; ============================================================
MENUTAB = HERE
        MENUNAME "File"
        MENUNAME "Edit"
        MENUNAME "Search"
        MENULAST "Table"
        MENULINE "NNew sheet",'N'+$80
        MENULINE "OOpen",15
        MENULINE "SSave",19
        MENULINE "ASave as",1
        MENULINE "FFUNCTION.TXT again",'F'+$80
        STI #0
        MENULINE "UUndo",26
        MENULINE "RRedo",25
        MENULINE "XCut",24
        MENULINE "CCopy",3
        MENULINE "VPaste",22
        MENULINE "KMark",11
        MENULINE "EErase (Delete)",'E'+$80
        STI #0
        MENULINE "FFind",6
        MENULINE "GGo to cell",7
        MENULINE "OOnly rows with ...",'O'+$80
        MENULINE "TTop",20
        MENULINE "BBottom",2
        STI #0
        MENULINE "IInsert a row",'I'+$80
        MENULINE "DDelete the row",'D'+$80
        MENULINE "+Insert a column",'+'+$80
        MENULINE "-Delete the column",'-'+$80
        MENULINE "SSort A to Z",'S'+$80
        MENULINE "ZSort Z to A",'Z'+$80
        MENULINE "HHeading stays in sight",'H'+$80
        STI #0
