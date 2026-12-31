\ WARRIOR.FTH: Forth Warrior. You don't steer the heroine, you write the word that does
\
\   INCLUDE WARRIOR.FTH
\   : BRAIN BEGIN E WALK AGAIN ;        a very simple one: east, for ever
\   PLAY BRAIN                          from the first level on, until something goes wrong
\   3 TEST BRAIN                        level 3 alone
\   3 VISIT                             level 3, and you type each step yourself: E LOOK .   E WALK
\   HELP                                all the words that a brain can use
\
\ The game, its rules, its twelve levels and the two brains at the end are John Earnest's: Forth Warrior 2, from
\ https://github.com/JohnEarnest/Mako, games/Warrior2. His licence is the WTFPL, version 2: everybody may do with it
\ what they want. He wrote it for a console and a Forth of his own, with pictures. This one is written anew for a
\ text screen and standard Forth, for VMH11 in 2026. What is different: BEGIN is called PLAY here, and the kind KEY
\ is called DOORKEY, for Forth has a BEGIN and a KEY already. VISIT is new. Cycles are not counted.

REQUIRE GFORTH.FTH                      \ for RANDOM

\ ---- the words for places. A level is 15 rows of 20 places, and each place holds one of these
0 CONSTANT FLOOR    1 CONSTANT WALL    2 CONSTANT STAIRS   3 CONSTANT DOOR
4 CONSTANT DOORKEY  5 CONSTANT GEM     6 CONSTANT SLIME    7 CONSTANT SPIKES
8 CONSTANT START                        \ only in the pictures of the levels: she starts here
0 CONSTANT N   1 CONSTANT E   2 CONSTANT S   3 CONSTANT W

\ ---- the levels are pictures, further down. LEVEL: begins one, and | is one row of it
20 CONSTANT WIDE   15 CONSTANT HIGH   WIDE HIGH * CONSTANT PLACES
20 CONSTANT MOST                        \ levels. There is room for some of yours
CREATE LEVELS MOST CELLS ALLOT          \ where each one is in memory: how many rows, its name, and the rows
VARIABLE HOW-MANY   0 HOW-MANY !
: KEEP ( addr u -- )   HERE SWAP DUP ALLOT MOVE ;       \ a text goes into the dictionary
: LEVEL: ( "its name" -- )
  HOW-MANY @ MOST = ABORT" too many levels"
  HERE  LEVELS HOW-MANY @ CELLS + !  1 HOW-MANY +!
  0 ,  1 PARSE DUP C, KEEP ;            \ no line has a character 1 in it, so this takes the rest of the line
: | ( "row" -- )
  PARSE-NAME DUP WIDE <> ABORT" a row has 20 places"
  KEEP  1  LEVELS HOW-MANY @ 1- CELLS + @  +! ;

\ ---- the game as it stands
CREATE BOARD PLACES ALLOT               \ what is at each place
VARIABLE HER                            \ where she is: 0 to 299, by rows
VARIABLE LEVEL#   VARIABLE HEARTS   VARIABLE #GEMS   VARIABLE #KEYS   VARIABLE KILLS   VARIABLE ACTIONS
VARIABLE ALONE                          \ this level alone?
VARIABLE BY-HAND                        \ is somebody typing the steps?
VARIABLE PLAYING   FALSE PLAYING !
VARIABLE PAUSE

\ Slimes move every other turn. AT is where one is, or 0 if it is dead (place 0 is always wall), and AWAKE is true
\ if it is going to move in this turn
24 CONSTANT MOST-SLIMES
CREATE SLIMES MOST-SLIMES 2* CELLS ALLOT
: AT ( slime -- addr )   2* CELLS SLIMES + ;
: AWAKE ( slime -- addr )   AT CELL+ ;
: SLIME-AT ( place -- slime )   MOST-SLIMES 0 DO DUP I AT @ = IF DROP I UNLOOP EXIT THEN LOOP DROP 0 ;

: KIND ( place -- kind )   BOARD + C@ ;
: PUT ( kind place -- )   BOARD + C! ;
CREATE WAYS  -20 , 1 , 20 , -1 ,        \ how far it is to the next place north, east, south and west
: NEXT-TO ( place direction -- place )   CELLS WAYS + @ + ;
: WAY? ( direction -- direction )       \ is it one?
  DUP 0 4 WITHIN 0= ABORT" that is no direction" ;
: BESIDE ( direction -- place )   WAY? HER @ SWAP NEXT-TO ;

\ ---- the screen: a line of text, the level, and below it room for what your program prints
: PLACE-XY ( place -- )   WIDE /MOD 2 + SWAP 2* SWAP AT-XY ;
: BELOW ( -- )   0 18 AT-XY  27 EMIT ." [J" ;           \ to line 18, and everything from there on is wiped away
: OPEN? ( place -- flag )               \ is it a place, and not wall?
  DUP 0 PLACES WITHIN IF KIND WALL <> ELSE DROP FALSE THEN ;
: EDGE? ( place -- flag )               \ a wall is drawn only if there is something beside it
  FALSE SWAP  2 -1 DO  2 -1 DO  DUP I WIDE * + J + OPEN? IF NIP TRUE SWAP THEN  LOOP LOOP DROP ;
: DRAW ( place -- )
  DUP PLACE-XY
  DUP HER @ = IF DROP ." @" EXIT THEN
  DUP KIND CASE
    WALL OF  DUP EDGE? IF ." ##" ELSE ."   " THEN  ENDOF
    SLIME OF  DUP SLIME-AT AWAKE @ IF ." S" ELSE ." s" THEN  ENDOF
    S" .#>+k$S^" DROP OVER + C@ EMIT
  ENDCASE DROP ;
: STATUS ( -- )
  0 0 AT-XY ." Level " LEVEL# @ 2 .R ."    Hearts "
  5 0 DO I HEARTS @ < IF ." *" ELSE ." ." THEN LOOP
  ."    Keys " #KEYS @ 2 .R ."    Gems " #GEMS @ 2 .R ."    Slimes " KILLS @ 2 .R ;
: NAME ( -- addr u )   LEVELS LEVEL# @ CELLS + @  2 + COUNT ;
: SHOW ( -- )   PAGE 0 1 AT-XY NAME TYPE  PLACES 0 DO I DRAW LOOP  STATUS BELOW ;
: WAIT-A-LITTLE ( -- )   PAUSE @ MS BELOW ;              \ (what a brain has printed is seen for that long)

\ ---- the end: what happened, how far she got, and back to the prompt
: OVER! ( -- )
  FALSE PLAYING !  CR
  ." Level " LEVEL# @ .  ."  actions " ACTIONS @ .  ."  gems " #GEMS @ .  ."  slimes " KILLS @ .  CR
  BEGIN DEPTH WHILE DROP REPEAT  QUIT ;
: DIES ( -- )   HER @ PLACE-XY ." X" BELOW ;
: HURT ( -- )   -1 HEARTS +!  STATUS ;

\ ---- a level is taken from its picture. It is put in the middle, with walls all around
: ENTER-SLIME ( place -- )
  0 SLIME-AT  DUP AT @ ABORT" too many slimes in this level"
  SWAP OVER AT !  2 RANDOM 0= SWAP AWAKE ! ;
: FURNISH ( char place -- )             \ one character of the picture
  SWAP CASE
    '#' OF WALL ENDOF    '.' OF FLOOR ENDOF   '>' OF STAIRS ENDOF  '+' OF DOOR ENDOF
    'k' OF DOORKEY ENDOF '$' OF GEM ENDOF     '^' OF SPIKES ENDOF
    'S' OF DUP ENTER-SLIME SLIME ENDOF       '@' OF DUP HER ! FLOOR ENDOF
    TRUE ABORT" a level has a character that is none"
  ENDCASE SWAP PUT ;
: ARRIVE ( -- )
  BOARD PLACES WALL FILL  SLIMES MOST-SLIMES 2* CELLS ERASE
  LEVELS LEVEL# @ CELLS + @ @           ( rows )
  NAME +  OVER HIGH SWAP - 2/ WIDE *    ( rows picture place )          \ the picture comes right after the name
  ROT WIDE * 0 DO  OVER I + C@  OVER I + FURNISH  LOOP 2DROP
  SHOW WAIT-A-LITTLE ;

\ ---- what a slime does when it is awake: it hits her if she is beside it, or else creeps somewhere
: BESIDE-HER? ( place -- flag )   FALSE SWAP 4 0 DO DUP I NEXT-TO HER @ = IF NIP TRUE SWAP THEN LOOP DROP ;
: HIT ( -- )
  HURT HEARTS @ 1 < IF DIES ." Melted by a slime!" OVER! THEN ;
: CREEP ( slime -- )
  DUP AT @  DUP 4 RANDOM NEXT-TO        ( slime here there )
  DUP KIND FLOOR = IF
    FLOOR 2 PICK PUT  SLIME OVER PUT  ROT AT !          \ the board, and then the slime itself
    DRAW
  ELSE 2DROP DROP THEN ;
: SLIME-TURN ( slime -- )
  DUP AT @ 0= IF DROP EXIT THEN
  DUP AWAKE @ IF
    FALSE OVER AWAKE !
    DUP AT @ BESIDE-HER? IF HIT ELSE DUP CREEP THEN
  ELSE TRUE OVER AWAKE ! THEN
  AT @ DRAW ;

\ ---- after everything that takes a turn, the slimes have theirs, and then: is she on the stairs?
: TURN ( -- )
  1 ACTIONS +!
  MOST-SLIMES 0 DO I SLIME-TURN LOOP
  HER @ KIND STAIRS = IF
    WAIT-A-LITTLE
    ALONE @ IF ." She made it." OVER! THEN
    LEVEL# @ 1+ HOW-MANY @ = IF
      ." Victory! AHA! Treasure at last! ...oh. It is a shelf of Forth manuals." OVER! THEN
    1 LEVEL# +!  ARRIVE
  ELSE BY-HAND @ IF SHOW ELSE STATUS WAIT-A-LITTLE THEN THEN ;     \ what is typed may have pushed the picture up

\ ---- what a brain can do. ( direction -- ), and each is a turn
: GAME? ( -- )   PLAYING @ 0= ABORT" she is not in the dungeon. PLAY, TEST or VISIT" ;
: WAIT ( -- )   GAME? TURN ;
: WALK ( direction -- )
  GAME? BESIDE DUP KIND                 ( place kind )
  DUP SLIME = IF DIES ." Stepped on a slime and dissolved!" OVER! THEN
  DUP FLOOR = OVER SPIKES = OR OVER STAIRS = OR 0= IF BELOW ." Unable to walk there!" OVER! THEN
  HER @ ROT HER !  DRAW HER @ DRAW
  SPIKES = IF HURT  HEARTS @ 1 < IF DIES ." Impaled on spikes! Yeouch!" OVER! THEN THEN
  TURN ;
: ATTACK ( direction -- )
  GAME? BESIDE DUP KIND SLIME = IF
    0 OVER SLIME-AT AT !  FLOOR OVER PUT  1 KILLS +!  DUP DRAW
  THEN DROP TURN ;
: TAKE ( direction -- )
  GAME? BESIDE DUP KIND CASE
    DOORKEY OF  #KEYS @ 1+ 10 MIN #KEYS !  ENDOF
    GEM OF  1 #GEMS +!  HEARTS @ 1+ 5 MIN HEARTS !  ENDOF
    BELOW ." Nothing to pick up!" OVER!
  ENDCASE
  FLOOR OVER PUT DRAW TURN ;
: OPEN ( direction -- )
  GAME? BESIDE DUP KIND DOOR <> IF BELOW ." No door to open!" OVER! THEN
  #KEYS @ 0= IF BELOW ." Can't open a door without a key!" OVER! THEN
  -1 #KEYS +!  FLOOR OVER PUT DRAW TURN ;

\ ---- what a brain can ask. It counts as an action, but the slimes don't move
: LOOK ( direction -- kind )   GAME? BESIDE KIND  1 ACTIONS +! ;
: LISTEN ( -- n )   GAME? 0 MOST-SLIMES 0 DO I AT @ IF 1+ THEN LOOP  1 ACTIONS +! ;     \ how many slimes are here
: HEALTH ( -- n )   HEARTS @ ;   : GEMS ( -- n )   #GEMS @ ;
: KEYS ( -- n )   #KEYS @ ;      : LEVEL ( -- n )   LEVEL# @ ;

\ ---- begin
: BEGIN-AT ( level -- )
  DUP 0 HOW-MANY @ WITHIN 0= ABORT" there is no such level"
  FALSE BY-HAND !  LEVEL# !  5 HEARTS !  0 #GEMS !  0 #KEYS !  0 KILLS !  0 ACTIONS !
  TICKS SEED +!  TRUE PLAYING !  ARRIVE ;
: PLAY ( "brain" -- )   ' FALSE ALONE !  0 BEGIN-AT  EXECUTE  BELOW ." Your word has ended." OVER! ;
: TEST ( level "brain" -- )   ' TRUE ALONE !  SWAP BEGIN-AT  EXECUTE  BELOW ." Your word has ended." OVER! ;
: VISIT ( level -- )   TRUE ALONE !  BEGIN-AT  TRUE BY-HAND ! ;
: SLOW   500 PAUSE ! ;   : FAST   20 PAUSE ! ;   : NORMAL   120 PAUSE ! ;   NORMAL

: HELP
  PAGE ." You are Liz, and she does what your word says." CR
  CR ." PLAY BRAIN    all levels with your word BRAIN       3 TEST BRAIN   level 3 alone"
  CR ." 3 VISIT       level 3, and you type each step       FAST NORMAL SLOW" CR
  CR ." A direction is N, E, S or W. Say it first: E WALK. Each of these is a turn:"
  CR ."   WALK    one step        ATTACK  a slime        TAKE  a gem or a key"
  CR ."   OPEN    a door, with a key                     WAIT  (no direction)" CR
  CR ." To know more, without a turn:"
  CR ."   E LOOK gives FLOOR WALL STAIRS DOOR DOORKEY GEM SLIME or SPIKES"
  CR ."   LISTEN gives how many slimes are here. HEALTH, KEYS, GEMS, LEVEL give a number too" CR
  CR ." @ Liz   . floor   # wall   > stairs down   + door   k key   $ gem: heals a heart"
  CR ." ^ spikes: cost a heart   s slime, resting   S slime, about to move" CR
  CR ." You have 5 hearts. Don't step on a slime. The stairs lead to the next level."
  CR ." Ctrl-C stops a brain. Two are here already: DUMMY and LEFTHAND. SEE DUMMY shows it" CR ;

\ ---- the levels. You can add your own at the end: the edge of the picture has to be wall

LEVEL: Onward to Adventure
| #####@........>#####

LEVEL: The Almighty Dollar
| #######.$.##########
| #######.#.##########
| #####@........>#####
| ##########.#.#######
| ##########.$.#######

LEVEL: Serpentine
| #####..$...###@#####
| #####.####.###.#####
| #####$####$###.#####
| #####.####.###.#####
| #####..>##..$..#####

LEVEL: Labyrinth
| ##@..##...$...######
| ####.##.#####.######
| ####.##.#####.######
| ####.##....#.....###
| ####.##.##.##.##.###
| ####.##.##$##.##.###
| ####....##.##.##>###
| ####.##.##....######
| ####.##.#####.######
| ####......$##...k###

LEVEL: A Slime Appears
| #####@....S...>#####

LEVEL: Islands
| #######....S.....###
| #######.########.###
| #######.########.###
| ###.....########.###
| ###.###.###>.....###
| ###.###.########.###
| ###.#@#.########.###
| ###.#.#....S.....###
| ###.#.#.############
| ###.....############

LEVEL: Glitter
| ###@......$....#####
| #####.$......S.#####
| #####...$......#####
| #####.......$..#####
| #####$.........#####
| #####..S.$.....#####
| #####........$..>###

LEVEL: Priorities
| #######$####$#######
| #######^....^#######
| #######.$..$.#######
| ####@..........>####
| #######.$..$.#######
| #######^....^#######
| #######$####$#######

LEVEL: Thumbs Down
| ###$#..^..S......###
| ###$#.S....^.S.#.###
| ###$#...S^.....#.###
| ###$#.^.....S.^#.###
| ###$#S.........#.###
| ###$#..S.S^....#.###
| ###.@.^......S.#>###

LEVEL: Double Doors
| ##########k#########
| ########$#.#.#######
| #######......$######
| #######.############
| #####@..+..+..>#####
| ##########.#########
| #######....#########
| #######$#.##.#######
| #########....$######

LEVEL: The Hive
| ###@#.#^..#.S.#.+S##
| ###.#.$.#...#...#.##
| ###.#.#.#$#.#^#$#.##
| ###S..#.^.#...#.#.##
| ###.#...#S..#$..#.##
| ###.#^#.#.#^#.#.#.##
| ###...#$..#...#S#.##
| ###.#...#k.S#...#.##
| ###.#.#S#.#.#.#.#.##
| ###^..#...#...#^#>##
| #####.$.#^..#$..####

LEVEL: Fire Walk With Me
| #####...^$.^$..#####
| ####...^..^.....####
| ###@..^....^....>###
| ####...^^..^....####
| #####...$^.$^..#####

\ ---- two brains to begin with
: DUMMY ( -- )                          \ on as long as it can, and then try the next direction
  E BEGIN
    DUP LOOK DUP STAIRS = SWAP FLOOR = OR IF DUP WALK ELSE 1+ 4 MOD THEN
  AGAIN ;

CREATE DOING                            \ what to do about each kind of place, in the order of their numbers
  ' WALK ,  0 ,  ' WALK ,  ' OPEN ,  ' TAKE ,  ' TAKE ,  ' ATTACK ,  ' WALK ,
: DO-IT ( direction -- direction flag )         \ false if it is a wall
  4 MOD DUP LOOK DUP WALL = IF DROP FALSE EXIT THEN
  OVER SWAP CELLS DOING + @ EXECUTE  TRUE ;
: TRY ( direction -- direction )        \ first to the left, then straight on, then right, then back
  1- 4 0 DO  DO-IT IF UNLOOP EXIT THEN 1+  LOOP ;
: LEFTHAND ( -- )                       \ along the wall on the left
  E BEGIN TRY AGAIN ;

CR .( : BRAIN BEGIN E WALK AGAIN ;   and then   PLAY BRAIN   or   HELP ) CR
