; ============================================================
;  What this ROM says, and the names of its functions. The program stores them in RAM when the power comes on
; ============================================================
; ---- the errors, as Google names them. They are in one page, and an error's number is the low half of its address
        AT   TXT
E_REF   = HERE
        TEXT "#REF!\0"
E_DIV   = HERE
        TEXT "#DIV/0!\0"
E_NAME  = HERE
        TEXT "#NAME?\0"
E_VAL   = HERE
        TEXT "#VALUE!\0"
E_NUM   = HERE
        TEXT "#NUM!\0"
E_NA    = HERE
        TEXT "#N/A\0"
E_SYN   = HERE
        TEXT "#ERROR!\0"
T_TRUE  = HERE
        TEXT "TRUE\0"
T_FALSE = HERE
        TEXT "FALSE\0"
; ---- messages. A name that begins with A is a question
M_UNSAVED = HERE
        TEXT "not saved\0"
M_KEYS  = HERE
        TEXT "^S save ^O open ^K mark ^C ^V copy ^Z undo / more\0"
M_SAVED = HERE
        TEXT "Saved\0"
M_FULL  = HERE
        TEXT "The sheet is full\0"
M_ROOM  = HERE
        TEXT "No room there\0"
M_NOUNDO = HERE
        TEXT "Nothing to take back\0"
M_NOCLIP = HERE
        TEXT "Nothing copied yet\0"
M_NOTF  = HERE
        TEXT "Not found\0"
M_MARK  = HERE
        TEXT "Marked from here: arrows, then ^C ^X ^V or Del\0"
M_NC    = HERE
        TEXT "No card\0"
M_OLD   = HERE
        TEXT "Card too old\0"
M_FAIL  = HERE
        TEXT "Card error\0"
M_NOT   = HERE
        TEXT "The card is not formatted\0"
M_CFULL = HERE
        TEXT "Folder full: 255 files. NOT saved\0"
M_BIG   = HERE
        TEXT "Too big for the sheet: \0"
A_FIND  = HERE
        TEXT "Find:\0"
A_ONLY  = HERE
        TEXT "Only rows with:\0"
A_GOTO  = HERE
        TEXT "Go to:\0"
A_NAME  = HERE
        TEXT "Save as:\0"
A_DROP  = HERE
        TEXT "This sheet is not saved. Open another, and lose it? (Y or N)\0"
A_OVER  = HERE
        TEXT "There is a file of that name. Write over it? (Y or N)\0"
A_SAVING = HERE
        TEXT "Saving\0"
A_READ  = HERE
        TEXT "Reading the card\0"
A_LIST  = HERE
        TEXT "Arrows: choose   Enter: open   Esc: back to the sheet\0"
A_MENU  = HERE
        TEXT "Row: Insert Delete  Col: + -  Sort Zsort  Heading  Only  Goto  Functions\0"
L_TITLE = HERE
        TEXT "VMH11 SHEET. The files\0"
L_NEW   = HERE
        TEXT "(new sheet)\0"
M_CSV   = HERE
        TEXT ".CSV\0"
M_FUN   = HERE
        TEXT "FUNCTION.TXT\0"
