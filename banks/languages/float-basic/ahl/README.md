# BASIC Computer Games

98 games from David Ahl's *BASIC Computer Games* of 1978, the book that a generation typed in. They run on [Decimal BASIC](../../../../docs/fbasic.md), ROM bank 2, as they were printed: not a line is changed.

**On the simulator page** they are in the list, and picking one types it in and starts it. They are in the card's folder `BAS` too: `LOAD "HAMURABI"`, and `RUN`.

**On a card of your own:** `python3 tools/card.py make CARD.IMG banks/languages/float-basic/ahl` makes one with all of them on it.

**Answer in capitals.** The book's computers had no others, so a game takes `YES`, and not `yes`. Ctrl-C ends a game that does not end by itself.

Whose they are, and what Ahl says about using them: [`LICENSE.txt`](LICENSE.txt).

## Left out

| | Why |
|---|---|
| Bunny, Love | They draw a picture that belongs to somebody else |
| Chief, Russian Roulette | They have not aged well |

## The games

The simulator reads this table: a game that is added here is on the page the next time that it is built.

| File | What it is | How it goes |
|---|---|---|
| `ACEYDUCY.BAS` | Acey Ducey, a card game | Two cards are dealt: bet that the next one falls between them. |
| `AMAZING.BAS` | a maze with one way through | Give a width and a length, as 15,20. The width can be 23 at most to fit the screen. |
| `ANIMAL.BAS` | guesses your animal, and learns | Think of an animal and answer YES or NO. If it is wrong, you teach it yours. LIST in place of an answer names all that it knows. |
| `AWARI.BAS` | an African game of beans and pits | You have the six pits at the bottom, 1 to 6 from the left. Empty one, and its beans go round one by one. |
| `BAGELS.BAS` | find a number of three digits | PICO is a right digit in the wrong place, FERMI one in the right place, and BAGELS nothing at all. |
| `BANNER.BAS` | big letters for a banner | HORIZONTAL and VERTICAL are how big a dot is: 1 and 1 to begin with. CHARACTER is what it is drawn with, or ALL. Then your text. |
| `BASKTBAL.BAS` | basketball, for Dartmouth | The defence is 6, 6.5, 7 or 7.5, and your shots are 1 to 4. A shot of 0 is to change the defence. |
| `BATNUM.BAS` | take from the pile, against the computer | You set the pile, who wins, and the least and the most that may be taken at a time. |
| `BATTLE.BAS` | find the ships from a code | The numbers show where a fleet of six ships is, in code. Shoot at a place with two numbers from 1 to 6, as 3,4. |
| `BLAKJACK.BAS` | Blackjack, for up to 7 players | After the bets: H is hit, S stand, D double down and / split. |
| `BOMBARD.BAS` | your platoons against the computer's | Hide four platoons in the 25 outposts, and then fire at its outposts, turn by turn. |
| `BOMBSAWY.BAS` | a bomber in World War II | Choose a side, a plane and a target, and say how many missions you have flown. |
| `BOUNCE.BAS` | a bouncing ball, drawn | Try .1, then 30, then .9. The last is how well it bounces, below 1. It asks again when it is done: Ctrl-C ends it. |
| `BOWLING.BAS` | ten pins, for up to 4 players | Type ROLL for each ball. |
| `BOXING.BAS` | three rounds of boxing | Name two boxers, and say what yours does best and where he is weak. The four punches are 1 to 4. |
| `BUG.BAS` | build a bug before the computer does | It rolls the die for both. The body comes first, then the neck and the head, and then the rest. |
| `BULLFITE.BAS` | in the ring with a bull | Each time the bull charges, choose what you do with the cape, or go for the kill. The instructions are worth reading. |
| `BULLSEYE.BAS` | darts, for up to 20 players | Three ways to throw, from hard to easy, and 200 points win. |
| `BUZZWORD.BAS` | phrases for a report | Return for another phrase of educator-speak, and N to stop. |
| `CALENDAR.BAS` | a calendar for 1979 | For another year change line 130, which says what day it starts on. |
| `CHANGE.BAS` | the right change | Give a price and what was paid, and it counts out the notes and coins. |
| `CHECKERS.BAS` | checkers, against the computer | It moves first. A square is two numbers, across and up from 0,0 at the lower left. |
| `CHEMIST.BAS` | water it down, or it blows up | 7 parts of water to 3 parts of acid: how much water? You have nine lives. |
| `CHOMP.BAS` | bite the cookie, and leave the poison | For people only. A bite takes a square and all that is below it and right of it. |
| `CIVILWAR.BAS` | the battles of the American Civil War | You are the South, against the computer or another person. Money goes to food, pay and ammunition. |
| `COMBAT.BAS` | a small war | Divide 72,000 men over army, navy and air force, and then attack. |
| `CRAPS.BAS` | dice, for money | Bet, and it rolls for you. 7 and 11 win at once. |
| `CUBE.BAS` | from corner to corner, past the mines | From 1,1,1 to 3,3,3, one step in one direction at a time. |
| `DEPTHCHG.BAS` | find the submarine | Three numbers: across, up and how deep. It says which way you were off. |
| `DIAMOND.BAS` | a pattern of diamonds | Give an odd number from 5 to 21. |
| `DICE.BAS` | throws two dice, and counts | Say how many times. Some hundreds are enough to see the pattern. |
| `DIGITS.BAS` | it guesses what you will write | Write down thirty digits, each 0, 1 or 2. It sees them ten at a time, and guesses each one first. |
| `EVENWINS.BAS` | 27 marbles, and an even number wins | Take 1 to 4 each turn. It plays by a rule, and very well. |
| `EVENWIN2.BAS` | the same game, but it learns | It starts out badly and gets better with each game that it loses. |
| `FLIPFLOP.BAS` | turn every X into an O | Type a place from 1 to 10. One place may turn others too. 0 starts again, and 11 gives another puzzle. |
| `FOOTBALL.BAS` | football, for two people | The listing keeps the plays of each team in lines 1770 and 1780. The instructions print them. |
| `FTBALL.BAS` | football, for Dartmouth | You call the plays, 1 to 7, against the computer's team. |
| `FURTRADR.BAS` | a fur trader in 1776 | Divide your 190 furs over four kinds, and choose a fort to sell them at. The best prices are the farthest away. |
| `GOLF.BAS` | eighteen holes | Give your handicap and your weak spot, and then a club for each stroke. The game says what each number is. |
| `GOMOKO.BAS` | five in a row | You and the computer in turn, as 5,5. It does not see who has won. -1,-1 ends it. |
| `GUESSNUM.BAS` | guess the number | You say how high it may be. It says too high or too low, and how many guesses are enough. |
| `GUNNER.BAS` | hit the target | Give the angle of the gun, up to 89 degrees. Within 100 yards is a hit. |
| `HAMURABI.BAS` | rule Sumeria for ten years | Buy or sell land, feed the people and sow the fields. Each person needs 20 bushels a year. |
| `HANGMAN.BAS` | guess the word | A letter at a time, and ten wrong ones end it. |
| `HELLO.BAS` | a talk with the computer | It asks your name, and has advice on your troubles. |
| `HEXAPAWN.BAS` | six pawns, and it learns | On 3 by 3 squares. A move is from,to: 8,5. It remembers each move that lost. Ctrl-C ends it. |
| `HILO.BAS` | guess the jackpot | Six guesses between 1 and 100 dollars, and the right one wins them. |
| `HIGHIQ.BAS` | jump the pegs until one is left | Solitaire on the board that is shown first. A peg jumps over another into a hole, by the numbers. |
| `HOCKEY.BAS` | ice hockey, for two people | Two teams of six, whose names you give. The passes and the shots are numbers. |
| `HORSRACE.BAS` | bet on a horse | Up to 10 people bet, and the race runs over the screen. |
| `HURKLE.BAS` | find the Hurkle | It hides on a grid of 10 by 10. Five guesses, and it says which way to go. |
| `KINEMA.BAS` | three questions on a thrown ball | How high, how long, how fast? Within 15 percent is right. |
| `KING.BAS` | rule an island for eight years | Rallods for your people, for the fields and against pollution, and land to sell to industry. |
| `LETTER.BAS` | guess the letter | It says too high or too low, from A to Z. |
| `LIFE.BAS` | Conway's game of life | Draw a pattern with stars, a line at a time, and then DONE. A dot first keeps the spaces at the left. Ctrl-C ends it. |
| `LIFE2.BAS` | Life, as a fight for two | Each sets three pieces, and then one each turn, as 2,3. The colony that lives on wins. |
| `LITQUIZ.BAS` | a quiz on children's books | Four questions, with an answer from 1 to 4. |
| `LEM.BAS` | land on the moon, and steer | Three numbers each time: seconds, thrust in percent and the angle. The instructions are needed here. |
| `LUNAR.BAS` | land on the moon | Every ten seconds say how much fuel to burn: 0, or 8 to 200 pounds a second. This is the famous one. |
| `ROCKET.BAS` | land on the moon, with a picture | Every second a burn from 0 to 30. It draws how high you are. |
| `MASTRMND.BAS` | find the colours, and it finds yours | A guess is letters, as BWR. BOARD shows what you have tried, and QUIT gives up. |
| `MATHDICE.BAS` | sums with dice | For children: it draws two dice, and you add them up. Ctrl-C ends it. |
| `MUGWUMP.BAS` | find four Mugwumps | They hide on a grid of 10 by 10. It says how far off each one is. Ten guesses, as 3,7. |
| `NAME.BAS` | plays with your name | Backwards, and in the order of the alphabet. |
| `NICOMA.BAS` | guesses your number | Think of one from 1 to 100, and say what is left after dividing by 3, 5 and 7. A puzzle of about the year 90. |
| `NIM.BAS` | the old game of Nim, any size | You set the piles and what wins. Each turn take from one pile. |
| `NUMBER.BAS` | to 500 points | Guess from 1 to 5. Luck decides, and a jackpot doubles what you have. |
| `ONECHECK.BAS` | jump the checkers off the board | 48 checkers around the edge. Jump by the numbers, and 0 when you can do no more. |
| `ORBIT.BAS` | bomb a ship that you cannot see | It goes round your planet. Each hour give an angle and a distance, in hundreds of miles. |
| `PIZZA.BAS` | deliver the pizzas | A map of houses, and who ordered. Say where to go, across and up. |
| `POETRY.BAS` | writes verse without end | Phrases put together by chance, a little like Poe. Ctrl-C ends it. |
| `POKER.BAS` | draw poker, for money | 200 dollars each. A bet of 0 is to fold, and .5 to check. |
| `QUEEN.BAS` | one queen, to the corner | She moves left, down or both, and who gets to the last corner wins. The instructions show the board. |
| `REVERSE.BAS` | put the numbers in order | Say how many to turn round from the left. Nine numbers take some ten turns. |
| `ROCKSCIS.BAS` | rock, scissors, paper | Say how many games, up to 10, and then 3, 2 or 1. |
| `ROULETTE.BAS` | the wheel at Monte Carlo | Give the date first, as JANUARY 23, 1979. A bet is a number, from 1 to 50, and how much. |
| `SALVO.BAS` | battleships, on paper | Ten by ten squares. Type where your battleship, cruiser and two destroyers are, a square at a time, and keep them on paper. |
| `SINEWAVE.BAS` | a sine wave of words | Nothing to answer. It is over when 160 lines have gone by. |
| `SLALOM.BAS` | ski past the gates | INS for the instructions, MAX for the speeds, RUN to begin. Then 1 to 8 at each gate. |
| `SLOTS.BAS` | a one-armed bandit | Bet from 1 to 100 dollars. |
| `SPLAT.BAS` | open the parachute in time | Say how long to fall. The later the better, but not too late. It remembers how you did. |
| `STARS.BAS` | guess the number by the stars | From 1 to 100. More stars are closer, and there are seven guesses. |
| `STOCKMKT.BAS` | 10,000 dollars to invest | To buy type a number, to sell one with a minus. The prices go by chance. |
| `STARTREK.BAS` | Super Star Trek | Find the Klingons before the time is up. NAV, SRS, LRS, PHA, TOR, SHE, DAM and COM are the commands. TREKHELP explains them. |
| `TREKHELP.BAS` | the instructions for Super Star Trek | Answer Y, and read. Then load STARTREK. |
| `SYNONYM.BAS` | another word for it | Ten words. HELP gives you one of the answers. |
| `TARGET.BAS` | a shot in three dimensions | It says about where the target is. A shot is two angles and a distance, and it says how far off you were. |
| `PLOT3D.BAS` | a surface, drawn in stars | Line 5 is the formula. Change it, and RUN: the listing has some others. |
| `QUBIC.BAS` | four in a row, in a cube | A move is three digits, for the level, the row and the column, as 234. 0 shows the board, and 1 ends it. |
| `TICTAC1.BAS` | noughts and crosses, a quick one | The computer begins in the middle, which is 9, and the other squares go round it. |
| `TICTAC2.BAS` | noughts and crosses, with a board | Choose X or O, and squares 1 to 9. 0 gives up. |
| `TOWER.BAS` | the Towers of Hanoi | Two to seven disks. A disk is called by its size, 3 to 15, and goes to needle 1, 2 or 3. |
| `TRAIN.BAS` | the car and the train | A sum with two speeds: how long does the car take? Within 5 percent is right. |
| `TRAP.BAS` | trap the number between two | Give two numbers, the lower first. It says if you have it between them. |
| `MATCHES.BAS` | 23 matches, and the last one loses | Take one, two or three each turn. |
| `WAR.BAS` | the card game of war | It shows two cards, and the higher takes them. NO ends it. |
| `WEEKDAY.BAS` | the day you were born | Give today's date as 12,30,2026 and then yours. It says how you spent your life so far. |
| `WORD.BAS` | find a word of five letters | It shows the letters that are right. A ? gives up. |
