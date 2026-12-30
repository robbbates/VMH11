\ EDIT.FTH: an editor for blocks, on the whole screen
\
\   INCLUDE EDIT.FTH        and then, for block 1:   1 EDIT
\   1 LOAD                  runs what is in it
\
\ A block is 1024 characters: 16 lines of 64. They have no line ends: all 64 characters are always there, blanks too.
\ Blocks are in the file BLOCKS.FB on the card, or in the one that USE NAME.FB names.
\
\   arrows, Enter           move                    Ctrl-Y  takes the line out
\   any character           is written here         Ctrl-O  puts an empty line in
\   Backspace               takes the one before    Ctrl-L  copies this line to the next
\   Ctrl-D                  takes this one out      Ctrl-S  writes it to the card
\   Ctrl-A                  puts a blank in         Esc     ends, and writes it to the card
\   page up, page down      the block before, and the one after

64 CONSTANT WIDE   16 CONSTANT HIGH
VARIABLE CURSOR                         \ 0 to 1023
3 CONSTANT LEFT   2 CONSTANT TOP        \ where the block is on the screen

: BUFFER ( -- addr )   SCR @ BLOCK ;    \ asked for each time: BLOCK knows where it is, and that costs nothing if it is there
: COLUMN ( -- n )   CURSOR @ WIDE MOD ;
: ROW ( -- n )   CURSOR @ WIDE / ;
: LINE ( row -- addr )   WIDE * BUFFER + ;
: AT-CURSOR ( -- addr )   CURSOR @ BUFFER + ;
: REST ( -- n )   WIDE COLUMN - ;       \ how many from the cursor to the end of its line

: .LINE ( row -- )   DUP TOP + LEFT SWAP AT-XY  LINE WIDE TYPE ;
: .FROM ( row -- )   HIGH SWAP DO I .LINE LOOP ;
: .RULE   LEFT 1- SPACES ." +" WIDE 0 DO [CHAR] - EMIT LOOP ." +" ;
: .ALL
  PAGE ." Block " SCR @ . ."   Esc ends. Ctrl-Y takes a line out, Ctrl-O puts one in"
  0 TOP 1- AT-XY .RULE
  HIGH 0 DO  0 TOP I + AT-XY I 2 .R ." |" LEFT WIDE + TOP I + AT-XY ." |"  LOOP
  0 TOP HIGH + AT-XY .RULE
  0 .FROM ;

: MOVES ( n -- )   CURSOR @ + 1023 AND CURSOR ! ;       \ round from the end to the start
: WRITE ( char -- )   DUP EMIT  AT-CURSOR C! UPDATE  1 MOVES ;
: TAKE   AT-CURSOR DUP 1+ SWAP REST 1- MOVE  BL ROW LINE WIDE 1- + C!  UPDATE ROW .LINE ;
: BLANK-IN   AT-CURSOR DUP 1+ REST 1- MOVE  BL AT-CURSOR C!  UPDATE ROW .LINE ;
: BELOW ( -- n )   HIGH 1- ROW - WIDE * ;       \ how many characters are under this line
: LINE-OUT   ROW LINE DUP WIDE + SWAP BELOW MOVE  HIGH 1- LINE WIDE BLANK  UPDATE ROW .FROM ;
: LINE-DOWN   ROW LINE DUP WIDE + BELOW MOVE  UPDATE ROW .FROM ;        \ the line is there twice now
: LINE-IN   LINE-DOWN  ROW LINE WIDE BLANK  ROW .LINE ;
: ANOTHER ( n -- )   SCR @ + 0 MAX 127 MIN SCR !  .ALL ;

: CTRL ( "char" -- char )   CHAR 31 AND POSTPONE LITERAL ; IMMEDIATE

: DOES-KEY ( key -- flag )              \ true if it was Esc
  CASE
    K-UP OF -64 MOVES ENDOF     K-DOWN OF 64 MOVES ENDOF
    K-LEFT OF -1 MOVES ENDOF    K-RIGHT OF 1 MOVES ENDOF
    309 OF -1 ANOTHER ENDOF     310 OF 1 ANOTHER ENDOF          \ page up and page down
    13 OF REST MOVES ENDOF
    8 OF COLUMN IF -1 MOVES TAKE THEN ENDOF
    127 OF COLUMN IF -1 MOVES TAKE THEN ENDOF
    CTRL D OF TAKE ENDOF        CTRL A OF BLANK-IN ENDOF
    CTRL Y OF LINE-OUT ENDOF    CTRL O OF LINE-IN ENDOF
    CTRL L OF LINE-DOWN ENDOF   CTRL S OF SAVE-BUFFERS ENDOF
    27 OF TRUE EXIT ENDOF
    DUP BL 127 WITHIN IF DUP WRITE THEN
  ENDCASE FALSE ;

: EDIT ( n -- )
  SCR !  0 CURSOR !  .ALL
  BEGIN  COLUMN LEFT + ROW TOP + AT-XY  EKEY DOES-KEY UNTIL
  0 TOP HIGH + 1+ AT-XY  FLUSH ;
