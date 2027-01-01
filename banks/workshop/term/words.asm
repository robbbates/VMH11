; ============================================================
;  What this ROM says
; ============================================================
        AT   TXT                ; to the modem
        MDTEXTS
T_ATD   = HERE
        TEXT "ATD"
        STI #34                 ; (")
        STI #0
T_ATW   = HERE
        TEXT "ATW\0"
T_ATWQ  = HERE
        TEXT "ATW"
        STI #34
        STI #0
T_ATE1  = HERE
        TEXT "ATE1\0"
T_ATI   = HERE
        TEXT "ATI0\r\0"
T_S45   = HERE
        TEXT "ATS45=3\0"
T_S450  = HERE
        TEXT "ATS45=0\0"
T_ATG   = HERE
        TEXT "AT&G"
        STI #34
        STI #0
T_TTYPE = HERE                  ; to the other side: "a VT100", and "80 by 24", as Telnet says it
        BYTES 255,250,24,0
        TEXT "vt100"
        BYTES 255,240
T_TTYPN = 11
T_NAWS  = HERE
        BYTES 255,251,31,255,250,31,0,80,0,24,255,240
T_NAWSN = 12
T_8BITS = HERE
        BYTES 255,251,0,255,253,0
T_WELL  = HERE                  ; and as a VT100 says it: "I am well", and "a VT100 with everything"
        STI #27
        TEXT "[0n"
T_DA    = HERE
        STI #27
        TEXT "[?1;2c"
T_BEGIN = HERE                  ; to our terminal: see ANEW
        STI #27
        TEXT "[?7l"
        STI #27
        TEXT "[1;24r"
        STI #27
        TEXT "[24H\n"
        STI #27
        TEXT "[6n\0"
TXTE    = HERE                  ; (no more than a page: tools/test_term.py looks)
        AT   TX2
M_HELP  = HERE
        TEXT "Enter: call   Esc: the menus.   During a call: Ctrl-]\0"
M_LOOK  = HERE
        TEXT "Looking for the modem ...\0"
M_NOCAR = HERE
        TEXT "This needs the card with a second UART and an ESP32, and there is none\0"
M_NOMOD = HERE
        TEXT "The card is there, but its modem does not answer\0"
TX2E    = HERE
        AT   TX3
M_CALL  = HERE
        TEXT "Calling ...\0"
M_QUIET = HERE
        TEXT "The modem did not answer\0"
M_SAYS  = HERE
        TEXT "The modem says: \0"
M_FIRST = HERE
        TEXT "First hang up: Esc C H\0"
M_ENDED = HERE
        TEXT "The call has ended. Any key: the phone book\0"
M_ENDED1 = HERE
        TEXT "The call has ended\0"
M_HANG  = HERE
        TEXT "Hanging up ...\0"
M_KEY   = HERE
        TEXT "Ctrl-] opens the menus\n\0"
M_HAND  = HERE
        TEXT "This is the modem. Ctrl-] opens the menus\n\0"
TX3E    = HERE
        AT   TX4
Q_DIAL  = HERE
        TEXT "Address, as host:23 : \0"
Q_SET   = HERE
        TEXT "Our terminal has:  P plain ASCII   C CP437   U UTF-8\0"
Q_PASS  = HERE
        TEXT "Password: \0"
M_NOBOO = HERE
        TEXT "No PHONE.TXT on the card, in the folder TXT\0"
M_SCAN  = HERE
        TEXT "Looking for networks ...\0"
M_JOIN  = HERE
        TEXT "Enter: join it   Esc: back\0"
M_JOING = HERE
        TEXT "Joining ...\0"
TX4E    = HERE
        AT   TX5
T_HOW   = HERE
        TEXT "The letter of a menu, and then of a line. Or arrows, and Enter.  Esc: back\0"
M_JOINE = HERE
        TEXT "Joined\0"
T_TITLE = HERE
        TEXT "VMH11 TERMINAL    The phone book\0"
T_NETS  = HERE
        TEXT "VMH11 TERMINAL    The networks that the modem hears\0"
T_NOCON = HERE
        TEXT "No call\0"
T_HAND  = HERE
        TEXT "The modem, by hand\0"
T_UTF8  = HERE
        TEXT "UTF-8\0"
T_CP437 = HERE
        TEXT "CP437\0"
T_BACK  = HERE
        TEXT " lines back\0"
TX5E    = HERE
        AT   TX6                ; all that a transfer can end with is in this page
M_DONE  = HERE
        TEXT "Done\0"
M_STOP  = HERE
        TEXT "Stopped\0"
M_LOST  = HERE
        TEXT "It broke off\0"
M_FULL  = HERE
        TEXT "That folder of the card is full\0"
M_BIG   = HERE
        TEXT "Too big: 128K at the most\0"
M_NAME  = HERE
        TEXT "XMODEM says no name: type one\0"
M_NOFIL = HERE
        TEXT "No such file on the card\0"
M_NOSD  = HERE
        TEXT "No SD card that can be read\0"
M_WEBNO = HERE
        TEXT "The modem could not get it\0"
M_NOCAL = HERE
        TEXT "That needs a call\0"
M_CAPOF = HERE
        TEXT "What was captured is on the card\0"
TX6E    = HERE
        AT   TX7
Q_RECV  = HERE
        TEXT "Keep it as (Enter: YMODEM says it): \0"
Q_SEND  = HERE
        TEXT "Which file: \0"
Q_XY    = HERE
        TEXT "By  X XMODEM   Y YMODEM\0"
Q_CAP   = HERE
        TEXT "Capture into: \0"
Q_WEB   = HERE
        TEXT "http://\0"
Q_KEEP  = HERE
        TEXT "Keep it as: \0"
M_RECV  = HERE
        TEXT "Receiving \0"
M_SEND  = HERE
        TEXT "Sending \0"
M_WEB   = HERE
        TEXT "Getting \0"
T_ANY   = HERE
        TEXT ".  Any key goes on\0"
T_K     = HERE
        TEXT "K   Esc: stop\0"
T_CAP   = HERE
        TEXT "Capture\0"
T_LOOK  = HERE
        TEXT "Up Down  PgUp PgDn  Home End.   Esc: back\0"
TX7E    = HERE
        AT   MENUTAB
        MENUNAME "Call"
        MENUNAME "File"
        MENUNAME "Screen"
        MENULAST "Modem"
        MENULINE "PPhone book",$A0
        MENULINE "DDial an address",$A1
        MENULINE "HHang up",$A2
        STI #0
        MENULINE "RReceive a file",$A9
        MENULINE "SSend a file",$AA
        MENULINE "CCapture: on or off",$AB
        MENULINE "WGet one from the web",$AC
        STI #0
        MENULINE "BLook back",$A8
        MENULINE "LDraw it anew",$A3
        MENULINE "TWhat our terminal has",$A4
        STI #0
        MENULINE "WWi-Fi",$A5
        MENULINE "CTalk to it by hand",$A6
        MENULINE "IWhat it is set to",$A7
        STI #0
MENUTABE= HERE
