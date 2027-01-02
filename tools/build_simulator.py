#!/usr/bin/env python3
"""Put the machine, the ROM images, the programs, a card with CP/M, the p-System and the three Zorks into the simulator page.

    sh tools/build_roms.sh
    python3 tools/build_simulator.py --clone ../B8Script

Reads simulator/template.html, simulator/machine.js and simulator/modem.js, and writes simulator/index.html,
which opens in any browser. The B8Script programs, and the line on how to play each, come from
B8Script's web player, web/b8script.html in the clone. The page's card is the one that
tools/build_cpm.py makes, without Turbo Pascal, which is not ours to give: CP/M, its ready drive A:, and B8Script Lite on drive D:. Only the sectors that hold something
go into the page. The p-System's volumes are on it too, packed with deflate, and FLEX's drives 0 to 2: see volumes(). The stories are ZORK1.Z3, ZORK2.Z3 and ZORK3.Z3, whole: the page puts
them on its card as our own first three files.
"""
import argparse
import base64
import gzip
import html
import json
import os
import re
import sys
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_cpm                                        # noqa: E402
import cpm65                                            # noqa: E402
from asm80 import assemble                              # noqa: E402
import card as cardfile                                 # noqa: E402
import build_flex                                       # noqa: E402
import build_chip8                                      # noqa: E402
import build_elf                                        # noqa: E402
import build_kim1                                       # noqa: E402
import build_pet                                        # noqa: E402
import build_riscv                                      # noqa: E402
import flexdisk                                         # noqa: E402
import elfos                                            # noqa: E402
import os8                                              # noqa: E402
import places                                             # noqa: E402
import ref_calc                                         # noqa: E402
import psystem                                          # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
# Which ROM is in which ROM bank is what tools/build_roms.sh puts into the flash: see banks(). Here is the name of each,
# and its kind   b8s: a program goes in with Ctrl-R. basic: it is typed in, and RUN
#           cpm: what is picked from the menu is on its drive A: already, and only its command is typed
#           lisp: it is typed in, and then the expression that starts it
#           prolog: it goes on the card, and Prolog reads it from there: [family].
#           forth: a program is a file on the card, and picking one types INCLUDE and its name
#           smalltalk: a program's classes are a file on the card, and picking one types what reads it, and the line that starts it
#           zork: the stories are files on the card, and picking one starts it
#           6502: four computers, and its menu asks which. What is picked for the Apple 1 is typed at the monitor, for the KIM-1 it is
#               pressed on the panel's keys, or typed if it is unplugged, for the PET it is LOAD and RUN, and for CP/M-65 a command
#           files: there is nothing to pick. edit, sheet: nor here
#           calc: what is picked is a sum, and is typed
#           pascal: a program of the list is on unit 10 of its card, compiled, and is run there
#           flex: FLEX on the 6809, off its drives on the card: what is picked is typed at its prompt, +++
#           unix: a PDP-11. Unix is not on the page: a person brings its disk. What is picked is typed at its prompt, #, once it is logged in
#           elf: an 1802. What is picked is typed at Elf/OS's prompt, a colon
#           os8: a PDP-8 with OS/8 on its drive 0: what is picked is typed at its dot
#           chip8: the games are files on the card, and picking one presses the ROM's own keys. The page's keyboard holds down the panel's
#           zx81: the programs are files on the card, and picking one types LOAD and its name
#           riscv: the programs are files on the card, and picking one types its name in the ROM's own list
#           reversi, chess: there is nothing to pick, and they have keys of their own on a phone
#           test: the list is ways to break the board. free: there is nothing to load
NAMES = {'b8script': ('B8Script', 'b8s'), 'basic': ('BASIC', 'basic'), 'z80': ('CP/M on a Z80', 'cpm'), 'test': ('Test ROM', 'test'), 'lisp': ('Lisp', 'lisp'), 'prolog': ('Prolog', 'prolog'), 'forth': ('Forth', 'forth'), 'smalltalk': ('Smalltalk', 'smalltalk'),
         'zork': ('Zork and others', 'zork'), '6502': ('Apple 1, KIM-1, PET, CP/M-65', '6502'), 'files': ('Files', 'files'), 'edit': ('Text editor', 'edit'), 'sheet': ('Spreadsheet', 'sheet'), 'calc': ('Calculator', 'calc'), 'term': ('Terminal', 'term'), 'bench': ('Benchmarks', 'bench'), 'pascal': ('UCSD Pascal', 'pascal'),
         '6809': ('FLEX on a 6809', 'flex'), 'pdp11': ('PDP-11/40', 'unix'), 'pdp8': ('OS/8 on a PDP-8', 'os8'), 'elf': ('COSMAC ELF', 'elf'),
         'chip8': ('CHIP-8', 'chip8'), 'zx81': ('ZX81', 'zx81'), 'riscv': ('RISC-V', 'riscv'), 'reversi': ('Reversi', 'reversi'), 'chess': ('Chess', 'chess')}


def sheet_files():
    """What the spreadsheet has on the card: three sheets, and the functions that are formulas"""
    folder = os.path.join(places.folder('sheet'), 'files')
    return [(name, open(os.path.join(folder, name), 'rb').read()) for name in sorted(os.listdir(folder))]


def start_files():
    """The pages that Esc shows when a ROM has just started (banks/shared/start.asm). Lines end in CR and LF on the card"""
    folder = os.path.join(places.BANKS, 'shared', 'start')
    return [(name, open(os.path.join(folder, name), 'rb').read().replace(b'\r', b'').replace(b'\n', b'\r\n')) for name in sorted(os.listdir(folder))]


def term_files():
    """What the terminal has on the card: its phone book, with two entries more that are only in this page, and that our terminal has the letters of CP437, for the page's has them"""
    book = read(places.folder('term'), 'PHONE.TXT')
    at = book.index('\n#') + 1
    here = '# Only in this page\nEleven Chips BBS                     cp437 bbs.page:23\nA Linux machine                      utf8  linux.page:23\n\n'
    return [('PHONE.TXT', (book[:at] + here + book[at:]).replace('\n', '\r\n').encode('ascii')), ('TERM.SET', b'C\r\n')]


def zx81_files():
    """What the ZX81 has on the card: its own ROM, and its programs"""
    programs = os.path.join(places.ZX81, 'programs')
    return [(os.path.basename(path), open(path, 'rb').read()) for path in
            [os.path.join(places.ZX81, 'ZX81.ROM'), *(os.path.join(programs, f) for f in sorted(os.listdir(programs)) if f.endswith('.P'))]]


def zx81_terms():
    """Whose they are. The GPL wants to be told where the source is, too: it is in the public repository"""
    source, terms = 'Its source: github.com/robbbates/VMH11, in banks/computers/zx81/software/', os.path.join(places.ZX81, 'programs', 'terms')
    return [("The ZX81's ROM, open81. Copyright (C) 1981 Nine Tiles Networks Ltd. " + source + 'open81', (places.ZX81, 'open81', 'LICENSE')),
            ('FACTORY.P, by Sebastien Andrivet, and MAZEZAM.P, by Malcolm Tyrrell, for the ZX81. ' + source + 'programs/source', (places.ZX81, 'programs', 'source', 'factory', 'LICENSE')),
            *((f'{f[:-4]}: programs for the ZX81', (terms, f)) for f in sorted(os.listdir(terms)))]


def banks():
    """What is in each ROM bank, as tools/build_roms.sh has it: 'b8script', or None for an empty one."""
    command = read('tools', 'build_roms.sh').replace('\\\n', ' ').split('make_flash.py')[1]      # (it goes on over several lines)
    words = command.split('>')[0].split()
    return [None if word == '-' else os.path.basename(word)[:-4] for word in words]


# the stories on the page's card: the file, a word for the list, and what the line under the screen says
HOW = (' Type what you want to do: <code>open mailbox</code>, <code>go north</code> or just <code>n</code>, <code>take all</code>, <code>inventory</code>. '
       '<code>save</code> and <code>restore</code> ask for a name, and keep the game on the card.')
STORIES = [('ZORK1.Z3', 'Zork I — The Great Underground Empire', '<b>Zork I</b> (Infocom, 1980): the white house, the trap door, and 350 points of treasure below.' + HOW),
           ('ZORK2.Z3', 'Zork II — The Wizard of Frobozz', '<b>Zork II</b> (Infocom, 1981): deeper in, with a wizard who casts spells at you.' + HOW),
           ('ZORK3.Z3', 'Zork III — The Dungeon Master', '<b>Zork III</b> (Infocom, 1982): the last part, where the score is not of treasure.' + HOW),
           ('ADVENT.Z5', 'Adventure — the Colossal Cave, the first one of all', '<b>Adventure</b> (Will Crowther, 1976, and Don Woods, 1977; this version by Fredrik Ramsberg, 2024): a cave with 15 treasures and 350 points. <code>help</code> has its instructions.' + HOW),
           ('TRISTAM.Z3', 'Tristam Island — cast away in the Atlantic', '<b>Tristam Island</b> (Hugo Labrande, 2020): your small plane went down in a storm, and here you are.' + HOW),
           ('GHOSTS.Z5', 'The Ghosts of Blackwood Manor — a horror story', '<b>The Ghosts of Blackwood Manor</b> (Stefan Vogt, 2023): a writer, a house in Scotland, and Christmas 1986. A key goes on from its first page. <a href="https://8bitgames.itch.io/ghosts" target="_blank" rel="noopener">Its own page, with a box to buy</a>.' + HOW),
           ('VANYAR.Z5', 'Vanyar — a diamond, a dragon and a wizard', '<b>Vanyar</b> (Johan Berntsson and Mattias Geisler, 2026): a game in BASIC of 1986, told anew. 100 points.' + HOW),
           ('HORROR.Z3', 'The Library of Horror — short, to begin with', '<b>The Library of Horror</b> (Pablo Martinez and Fredrik Ramsberg): you want a job in a library. A small one.' + HOW)]
# the BASIC programs: a word on each for the menu, how to use it, and its keys on a phone
NUMBERS = ['7 8 9', '4 5 6', '1 2 3', 'Bs 0 Ret']
BASIC = {
    'CARAVAN': ('a trading game', 'Buy cheap, carry it over the desert and sell dear. Have 1,500 coins by the end of day 20. '
                'Answer with a letter or a number, then Return. The seed can be any number.', [['b s', 't w', 'q'], NUMBERS]),
    'FORMAT': ('formats the SD card', 'It erases everything on the card in the slot, and takes two minutes. Answer Y or N. (With P or ST it makes only that one folder.)', [['y', 'n'], []]),
    'GUESS': ('guess the number, 1 to 1000', 'It says too high or too low. The seed can be any number, and chooses the game.',
              [['y', 'n'], NUMBERS]),
    'MANDEL': ('the Mandelbrot set', 'In decimal numbers, 79 by 25. People time their old computers with this picture. Here it takes half a minute.', [[], []]),
    'MAZE': ('makes a maze', 'It carves a maze of 15 by 9 cells, and then prints it.', [[], NUMBERS]),
    'SIEVE': ("BYTE's benchmark", 'The primes up to 16,383, ten times. BYTE magazine compared the languages of 1981 with it. It takes a minute.', [[], []]),
    'LOAN': ('the payment on a loan', 'Give the amount, the interest in percent a year and the years. It prints the payment, and the first year.',
             [[], NUMBERS]),
    'PI': ('three old ways to pi', 'Leibniz, Wallis and Archimedes, each closer as it goes on.', [[], []]),
    'STATS': ('mean and standard deviation', 'Of the numbers in its DATA lines, with a bar for each.', [[], []]),
    'TEMPS': ('Fahrenheit and Celsius', 'A table, every 20 degrees.', [[], []]),
}
# the Prolog programs: a word on each, and what to ask
PROLOG = {
    'FAMILY': ('who is whose grandparent', 'Ask <code>grandparent(anna, Who).</code>, and <code>;</code> for the next answer. <code>ancestor(X, eva).</code> asks it the other way round.'),
    'MAP': ('a map in four colours', 'Ask <code>map(M).</code>, and <code>;</code> for another way to colour it.'),
    'TONGUE': ('a grammar that translates both ways', 'Ask <code>translate([duri, kesa, miron], E).</code> Then <code>translate(X, [the, child, sees, the, fox]).</code>, which is the other way.'),
    'ELIZA': ('a program that talks back', 'Ask <code>eliza.</code> and write to it, a line at a time: <code>i am tired of this</code>. <code>bye</code> ends it.'),
    'ZEBRA': ('five houses, and who has the zebra?', 'Ask <code>zebra(Who).</code> or <code>houses(H).</code> The puzzle stands in the program almost as it is told.'),
    'QUEENS': ('eight queens on a chessboard', 'Ask <code>queens(8, Q).</code>, and <code>;</code> for another way. <code>show(8).</code> draws one.'),
    'FARMER': ('the wolf, the goat and the cabbage', 'Ask <code>go.</code>, or <code>plan(P).</code> and <code>;</code> for the other way.'),
    'JUGS': ('four litres with a jug of five and one of three', 'Ask <code>go(4).</code>'),
    'LETTERS': ('SEND + MORE = MONEY', 'Ask <code>go.</code> for the sum. <code>two(T, W, O, F, U, R).</code> is TWO + TWO = FOUR, and <code>;</code> finds more.'),
    'TRAINS': ('the shortest way by train', 'Ask <code>way(delft, bern, W, Km).</code> and <code>;</code> for every way, or <code>best(delft, bern, W, Km).</code>'),
    'HANOI': ('the Towers of Hanoi', 'Ask <code>hanoi(3).</code>'),
    'KNIGHT': ('a knight visits every square', 'Ask <code>tour(5).</code> and wait a little.'),
    'TICTAC': ('noughts and crosses', 'Ask <code>play.</code> You are x: say a square from 1 to 9 and a full stop, <code>5.</code> It never loses.'),
    'GUESS': ('guesses your animal, and learns', 'Ask <code>play.</code> Answer <code>yes.</code> or <code>no.</code> <code>save(guess2).</code> keeps on the card what it has learned.'),
    'EXPERT': ('an expert on animals that explains itself', 'Ask <code>go.</code> Answer <code>yes.</code>, <code>no.</code> or <code>why.</code>'),
    'ADVENT': ('a small adventure', 'Ask <code>start.</code>, and then <code>look.</code> <code>go(north).</code> <code>take(lamp).</code>'),
    'CALC': ('reads a sum, and works it out', 'Ask <code>calc("2 + 3 * (4 - 1)", V).</code>, or <code>roman(N, "MCMLXXVII").</code>'),
    'DERIV': ('the derivative of a formula', 'Ask <code>slope(x^3 + 2*x + 1, S).</code>'),
    'NUMBERS': ('primes, factors, Fibonacci', 'Ask <code>primes(100, L).</code> or <code>factors(5040, L).</code> or <code>fib(40, F).</code>'),
    'SORTS': ('four ways to put a list in order', 'Ask <code>quick([3, 1, 4, 1, 5, 9, 2, 6], L).</code>'),
    'META': ('Prolog, written in Prolog', 'Ask <code>solve(mortal(X)).</code> <code>proof(mortal(X), P), show(P).</code> says why.'),
}
# the Lisp programs: a word on each for the menu, how to use it, what is typed to start it, and its keys on a phone
SMALLTALK = {
    'ANIMALS': ('it guesses your animal, and learns', 'Think of an animal, and say yes or no. If it does not find yours, it asks for a question that would have helped, and next time it knows. <code>zoo tree</code> shows all that it knows, and <code>Smalltalk save: \'ZOO\'</code> keeps it.',
                'zoo := Animals new\rzoo play\r', [['y n'], ['Ret', 'stop']]),
    'ROOMS': ('a small adventure that you can build on while you play it', 'The lighthouse is not lit, and a ship is coming. Say <code>north</code>, <code>take fish</code>, <code>look cat</code>. And then, in the middle of the game: <code>dig up the attic</code>, <code>make kite A red one.</code> After <code>quit</code> even the words of the game are yours to add to: the first lines of the file tell how.',
              'house := Adventure new\rhouse play\r', [['stop'], ['Ret']]),
    'ANTS': ('twelve ants, and each is a process', 'No ant knows of the others. Each has three rules: walk, take a crumb if you have none, and put yours down beside another one. <b>Look again after a few minutes:</b> there are heaps. The prompt goes on below: try <code>Processor</code>, and <code>Processor stop: 5</code>. Ctrl-O and then Ctrl-C ends them all.',
             "[Meadow new ants: 12] forkWide: 'ants'\r"),
    'ANTS (fussy)': ("ants that want two crumbs, and a bigger field: Robb's", 'Twenty of them. These put their crumb down only where <b>two</b> others are. So a crumb that lies alone is only ever taken away, and never gets company. It is the same program: <code>FussyAnt</code> is an <code>Ant</code> with one method of its own, <code>FussyAnt show: #likesIt</code>. For the first kind on the big field: <code>[Meadow new ants: 20] forkTall: \'ants\'</code>',
                     "[Prairie new ants: 20] forkTall: 'fussy ants'\r"),
    'PHIL': ('the dining philosophers, by Tim Budd', 'Five sit round a table, and between two of them lies one fork. To eat, one needs both. So each waits until his are free: <code>Philosopher show: #getForks</code>. What could go wrong? If all took the left one first, all would wait for ever.',
             "[DiningPhilosophers new diners: 5 dine: 4] fork: 'philosophers'\r"),
    'LIFE': ("Conway's game of life, by Julien Delplanque", 'Five cells to begin with, and it takes hundreds of generations until nothing new comes. Any key ends it. In a window beside all else: <code>[GameOfLife new run] forkWide: \'life\'</code>',
             'GameOfLife new run\r', [['stop'], ['other']]),
    'ELIZA': ('who listens, after Joseph Weizenbaum, 1966. By brackendev', 'Tell her what bothers you. She understands nothing at all: she turns your words round, and gives them back. <code>quit</code> ends it.',
              'eliza := Eliza new\reliza talk\r', [['stop'], ['Ret']]),
    'FOUR': ('four in a row, by W. Gerbert', 'You have the <code>X</code>. Say a column, 1 to 7. <code>q</code> ends it, and <code>game level: 5; play</code> makes it look farther ahead.',
             'game := ConnectFour new\rgame play\r', [['q', 'stop'], NUMBERS]),
    'MINES': ('Minesweeper, by Julien Delplanque', 'Say a row and a column: <code>3 5</code>. A number says how many of the eight boxes round it hold a mine. <code>! 3 5</code> puts a mark there. <code>q</code> ends it.',
              'MineField new play\r', [['! Spc', 'q', 'stop'], NUMBERS]),
    'MAZE': ('mazes, and the way out, by Sam Wilson', 'It is another one each time: <code>maze sidewinder; solve</code>. <code>maze binaryTree; show</code> digs in another way. Can you see what is wrong with that one?',
             'maze := Maze new wide: 14 high: 9\rmaze show\rmaze solve\r', [['stop'], ['Ret']]),
    'BLACKJCK': ('Blackjack, by Greg Donald', 'You have 200 chips. The keys work without Enter: <code>H</code> takes a card, <code>S</code> stands, <code>D</code> doubles the bet and takes one more, <code>P</code> splits a pair.',
                 'Blackjack new play\r', [['h s', 'd p', 'y n'], ['b q', '1 2 3', '4 5 stop']]),
    'QUEENS': ('eight queens on a chess board, by Tim Budd', 'Each queen is an object and knows only her neighbor. If she cannot stand anywhere, she asks that one to move on. ENTER shows the next answer, and <code>Q</code> ends it.',
               'Queens new show: 8\r', [['q', 'stop'], ['Ret']]),
    'TURING': ('a Turing machine, by Jan Gray', 'The busy beaver: with three states it writes six 1s on an empty tape, and stops by itself. The other example is <code>Turing new small</code>.',
               'Turing new beaver\r', [['stop'], ['Ret']]),
    'SHOP': ('an ice cream shop for one evening, by Tim Budd', 'Guests come, wait for chairs, eat, and leave. Would more chairs pay? <code>IceCreamStore new chairs: 25</code>', 'IceCreamStore new chairs: 15\r', [['stop'], ['Ret']]),
}

FORTH = {
    'TT': ('Tetris, by Dirk Uwe Zoller, 1994', '<code>J</code> left, <code>L</code> right, <code>K</code> turns, and the space bar drops. <code>P</code> is a pause, and <code>Q</code> gives up.', 'tt\r',
           [['. k', 'j . l', 'Spc'], ['p q', 'y n']]),
    'NIBBLES': ('a snake, by Ben Hoyt', '<code>I</code> is up, <code>K</code> down, <code>J</code> left, <code>L</code> right, and <code>Q</code> ends it. Eat the <code>&amp;</code>, and run into nothing.', 'NIBBLES\r',
                [['. i', 'j k l'], ['q']]),
    'WUMPUS': ('Hunt the Wumpus, by Anthony C Howe', 'You are in a cave of 20 rooms, and so is the Wumpus. The rules are on the screen: <code>S</code> shoots and <code>M</code> moves, and Enter after it.', 'play\r', [['s m', 'Ret'], NUMBERS]),
    'WARRIOR': ('a dungeon that you play by writing Forth', 'You don\'t steer Liz: your word does. This one only walks east, and gets as far as level 2. Write a better one: <code>HELP</code> has all the words it can use. <code>3 VISIT</code> lets you try them a step at a time, and <code>PLAY LEFTHAND</code> shows a brain that thinks a little. After John Earnest\'s Forth Warrior.',
                ': BRAIN BEGIN E WALK AGAIN ;\rPLAY BRAIN\r', [[], []]),
    'ROOMS': ('a small adventure, and the language it is written in', '<code>N</code>, <code>TAKE LAMP</code> and <code>OPEN CHEST</code> are Forth words like all others. The file says how: about 30 lines are the language, and what follows is the story.', '',
              [['. N', 'W S E', 'Ret'], []]),
    'LIFE': ("John Conway's game of life", 'It starts with a world by chance, and a key ends it. Then <code>GLIDER LIVE</code> starts it with a glider.', '', [['Spc'], []]),
    'QUEENS': ('eight queens on a chess board', 'All 92 ways, in three seconds. A word that calls itself.', '', [[], []]),
    'HANOI': ('the towers of Hanoi', 'Four discs. Try <code>6 HANOI</code>, and <code>SEE TOWER</code>.', '4 HANOI\r', [[], []]),
    'MANDEL': ('the Mandelbrot set', 'In whole numbers, with <code>*/</code>.', '', [[], []]),
    'MORSE': ('Morse code', 'Try <code>MORSE</code> with your own name after it. The table in the file reads like what it means.', 'MORSE HELLO WORLD\r', [[], []]),
    'SIEVE': ("BYTE's benchmark", 'The primes up to 16,383, ten times. BYTE magazine compared the languages of 1981 with it.', '', [[], []]),
    'LIFT': ('a lift, by Francois Laagel', 'Type <code>5G</code>: somebody in the lift wants to go to floor 5. <code>3U</code> and <code>6D</code>: somebody on floor 3 waits to go up, on 6 to go down. Esc ends it.', '', [['U D G', 'Esc'], NUMBERS]),
    'EDIT': ('an editor for blocks', 'A block is 16 lines of 64 characters on the card. The arrows move, and what you type is written there. Ctrl-Y takes a line out, Ctrl-O puts one in, and Esc ends and writes it to the card. Then <code>1 LOAD</code> runs block 1.', '1 EDIT\r', [[], []]),
}
LISP = {
    'INSIDE': ('a small adventure', 'You are inside a VMH11, and it has stopped. Two things are missing. Say one or two words: <code>north</code>, <code>take lamp</code>, <code>look</code>, <code>have</code>, <code>drop lamp</code>. <code>quit</code> ends it.',
               '(inside)', [['n s', 'e w'], ['Ret']]),
    'ANIMAL': ('guesses your animal, and learns', 'Answer <code>yes</code> or <code>no</code>. If it is wrong it asks for a question: write it in parentheses, <code>(does it have stripes)</code>. <code>(pp knows)</code> shows all that it knows.',
               '(animal)', [['y n', '( )'], ['Spc Ret']]),
    'GPS': ('the General Problem Solver', 'Tell it how things are and how you want them, and it finds out what to do. A hungry monkey, and then a maze. Try <code>(solve maze \'(5) \'(16))</code>. An idea of 1957, after Peter Norvig\'s program.',
            '(demo)', [['( )', 'Spc Ret'], NUMBERS]),
    'GRAMMAR': ('English by chance', 'It makes sentences from a grammar. <code>(speak 5)</code> makes five more, and <code>(tree)</code> shows how one is put together. After Peter Norvig\'s program.',
                '(speak 5)', [['( )', 'Spc Ret'], NUMBERS]),
    'PROLOG': ('a small Prolog, in Lisp', 'What you do not know has a <code>\'</code> in front of it. Ask <code>(?- (grandparent tom \'who))</code> or <code>(?- (join \'a \'b (1 2 3)))</code>, and say more with <code>(&lt;- (likes ada tea))</code>. After Peter Norvig\'s program.',
               "(?- (likes ada 'what))", [['( )', 'Spc Ret'], NUMBERS]),
    'EVAL': ('Lisp, written in Lisp', 'At its own prompt, <code>lisp&gt;</code>, type <code>(define fact (lambda (n) (if (= n 0) 1 (* n (fact (- n 1))))))</code> '
             'and then <code>(fact 5)</code>. Ctrl-C leaves. <code>(pp ev)</code> shows its heart.', '(lisp)', [['( )', 'Spc Ret'], NUMBERS]),
    'HANOI': ('the Towers of Hanoi', 'It moves three discs. Try <code>(hanoi 5)</code>, or <code>(pp move)</code> to see how.', '(hanoi 3)', [['( )', 'Spc Ret'], NUMBERS]),
    'QUEENS': ('eight queens on a chessboard', 'Six queens first, in less than half a second. <code>(queens 8)</code> takes two and a half.', '(queens 6)', [['( )', 'Spc Ret'], NUMBERS]),
    'DERIV': ('the derivative of a formula', "Try <code>(deriv '(+ (* 3 (* x x)) (* 5 x)) 'x)</code>.", "(deriv '(* x x) 'x)", [['( )', 'Spc Ret'], NUMBERS]),
    'ELIZA': ('a program that talks back', 'Say things in parentheses, with no commas or full stops: <code>(i am tired of this)</code>. <code>(bye)</code> ends it.',
              '(eliza)', [['( )', 'Spc Ret'], []]),
    'CHASE': ('a small game', 'You are <code>@</code>. Pick up the five <code>*</code> before <code>M</code> reaches you: w is up, s down, a left, d right, and q gives up.',
              '(chase)', [['w', 'a s d', 'q'], []]),
}
# CP/M's menu: what is typed, a word for the list, and what the line under the screen says. Then
# come the B8Script programs that tools/build_cpm.py put on drive D:, each run with B8S. Lite's are in user area 1 there
CPM = [('DIR\r', 'DIR — the files on the drive', 'Every file on the drive. <code>DIR B:</code> shows another drive, and <code>DIR *.COM</code> only the programs.'),
       ('STAT *.*\r', 'STAT — how big each file is', '<code>STAT</code> alone says how much room the drive has left, and <code>STAT DSK:</code> how the drive is laid out.'),
       ('TYPE HELLO.ASM\r', 'TYPE HELLO.ASM — shows a text', 'Ctrl-S stops the text where it is, and any key lets it go on.'),
       ('ASM HELLO\rLOAD HELLO\rHELLO\r', 'ASM, LOAD and run HELLO', '<b>Three commands:</b> <code>ASM HELLO</code> assembles HELLO.ASM, <code>LOAD HELLO</code> makes HELLO.COM of the hex file, and <code>HELLO</code> runs it.'),
       ('DUMP HELLO.ASM\r', 'DUMP — a file in hex', 'Any key stops it.'),
       ('ED NOTES.TXT\r', 'ED — the line editor', '<b>ED</b> is at its <code>*</code>. <code>i</code> and Return starts typing lines in, Ctrl-Z ends that, <code>b#t</code> shows them all, and <code>e</code> saves the file and leaves.'),
       ('DDT\r', 'DDT — the debugger', '<b>DDT</b> is at its <code>-</code>. <code>d100</code> shows memory, <code>l100</code> lists instructions, <code>a100</code> takes them in, and <code>g0</code> or Ctrl-C leaves.'),
       ('PIP B:=A:*.COM[V]\rDIR B:\r', 'PIP — copy every program to drive B:', '<b>PIP</b> copies files: here every .COM file to drive B:, reading each back to check it.')]
# What only the Z80 has, in ROM bank 9's menu
Z80 = [('BBCBASIC\r', 'BBC BASIC', '<b>BBC BASIC</b> for the Z80, by R. T. Russell. Lines go in with numbers: <code>10 PRINT SIN(1)</code>, then <code>RUN</code>, <code>LIST</code>, <code>SAVE "NAME"</code>. <code>*BYE</code> leaves.'),
       ('TURBOSET\r', 'TURBOSET — sets up your own Turbo Pascal 3', '<b>Turbo Pascal 3</b> is Borland\'s, and not on this page. If you have it, open or drop <code>TURBO.COM</code>, <code>TURBO.MSG</code> and <code>TURBO.OVR</code> one at a time. '
        'Then <code>TURBOSET</code> sets it up for this screen, once, and <code>TURBO</code> starts it.'),
       ('D:\rB8SE\r', 'B8SE — B8Script with its line editor', '<b>B8Script</b> as it is in ROM bank 0: <code>12 text</code> puts in line 12, and Ctrl-G runs it all. Ctrl-Z, or Ctrl-C twice, leaves.')]
# By other people, on drives B: and C:. tools/build_cpm.py has the list, and banks/computers/cpm-disk/others/README.md whose they are
OTHERS = [('B:\rSIGSEEK\r', 'Signal Seeker — a night at a relay station', '<b>Signal Seeker,</b> by Costin Stroie (MIT). Say 1 for the terminal. <code>,</code> and <code>.</code> tune, <code>&lt;</code> and <code>&gt;</code> in big steps: find a peak, and stay on it until it locks. <code>?</code> is the help.'),
          ('B:\rLIGHT\r', 'Lighthouse of Doom — an adventure', '<b>The Lighthouse of Doom,</b> by Steve Kemp (GPL 2). A ship is coming, and the light is out. <code>LOOK</code>, <code>DOWN</code>, <code>TAKE TORCH</code>, <code>INVENTORY</code>.'),
          ('B:\rGORILLA VT100\r', 'Gorillas', '<b>Gorillas,</b> by Francesco Sblendorio (GPL 2), after the one that came with MS-DOS. Two players: an angle, a speed, and the banana flies.'),
          ('B:\rCWORDLE\r', 'CWORDLE — a word in six guesses', '<b>CWORDLE,</b> by Kevin Boone (GPL 3). A letter in its right place is shown as <code>!X!</code>.'),
          ('B:\rFTM VT100\r', 'FTM — find that mine', '<b>Find That Mine,</b> by Miguel Garcia (GPL 3): a minesweeper in three sizes.'),
          ('B:\rGUESS\r', 'GUESS — a language model', '<b>A language model</b> of 40K, by HarryR (MIT or Apache 2). It has a thing in mind: ask <code>IS IT AN ANIMAL?</code> It answers YES, NO or MAYBE, and has to think for most of a minute.'),
          ('C:\rC -V HELLO.C\r', 'HI-TECH C — compile HELLO.C', '<b>HI-TECH C 3.09,</b> free for any use, kept up by Tony Nicholson. It makes HELLO.COM in half a minute: then <code>HELLO</code> runs it.'),
          ('C:\rF83\r', 'F83 — a Forth', '<b>F83,</b> by Henry Laxen and Mike Perry, 1983: public domain. <code>: SQ DUP * ;</code> makes a word, <code>12 SQ .</code> uses it, <code>BYE</code> leaves.'),
          ('C:\rALGOLM LUNAR\rRUNALG LUNAR\r', 'ALGOL-M — compile a lunar lander, and land', '<b>ALGOL-M,</b> of the Naval Postgraduate School, 1977. <code>USRMAN.TXT</code> is its manual, and there are five more <code>.ALG</code> programs.'),
          ('C:\rTE NOTES.TXT\r', 'TE — a screen editor', '<b>TE,</b> by Miguel Garcia (GPL 2). The arrows move, and Esc is the menu.'),
          ('C:\rRUN EL-E\r', 'EL-E — antennas, coils, filters', '<b>Electrical engineering and design,</b> by Joe Schrabal, WA2USS, 1979: free for use without profit. 9 is a dipole: say <code>14.2</code>.'),
          ('C:\rKCALC\r', 'KCALC — a scientific calculator', '<b>KCALC,</b> by Kevin Boone (GPL 3). Try <code>sqrt(2)*sin(pi/4)</code>. <code>list</code> shows its functions, and <code>quit</code> leaves.'),
          ('C:\rCAL 12 2026\r', 'CAL — a calendar', '<b>CAL,</b> by Kevin Boone (GPL 3): the month and the year.'),
          ('C:\rSCALC 1200/7\r', 'SCALC — a small calculator, decimal and hex', '<b>SCALC,</b> by Kevin Boone (GPL 3), in 2K. Whole numbers: <code>SCALC #FF+1</code>.'),
          ('C:\rSUNTIMES LAT=51.48 LONG=0 OFFSET=0 DATE=2026-12-31\r', 'SUNTIMES — sunrise and sunset', '<b>SUNTIMES,</b> by Kevin Boone (GPL 3): here for Greenwich. North and east are above 0, and the offset is the hours ahead of UTC.'),
          ('C:\rWTD\r', 'WTD — what to do', '<b>WTD,</b> by Miguel Garcia (GPL 2): a list of tasks, in the file TODO.TXT. <code>PRINT</code>, <code>ADD Call the bank</code>, <code>DONE 0</code>, <code>SAVE</code>, <code>QUIT</code>.')]
# The Apple 1's: what is typed at its monitor, a word for the list, and the line under the screen
ADVENTURE = 'Say what you want to do: <code>TAKE KEY</code>, <code>USE FLASHLIGHT</code>, and <code>N</code> to go north. <code>HELP</code> has all the commands, and <code>BACKUP 1</code> keeps your place until the power goes off.'
APPLE = [('C100R\rBASIC\rBD61R\r\r\r', 'Microsoft BASIC', '<b>Microsoft BASIC</b> 1.1 for the 6502, from 1976, off the card. Try <code>PRINT SQR(2)</code>. <code>SAVE "NAME"</code> and <code>LOAD "NAME"</code> use the card.'),
         ('C100R\rBASIC\rBD61R\r\r\r10 FOR A=0 TO 6.2 STEP .3\r20 PRINT TAB(30+25*SIN(A));"*"\r30 NEXT A\rRUN\r', 'Microsoft BASIC: a sine wave', 'BASIC, and a program of three lines typed in and run. <code>LIST</code> shows it.'),
         ('FF00.FF0F\r300: A9 C1 20 EF FF 4C 1F FF\r300R\r', 'The monitor: look, store and run', 'It shows sixteen bytes of the monitor itself, puts a program of eight bytes at <code>$0300</code>, and runs it: it prints an A.'),
         ('C100R\rCHESS\r1000R\rC', 'Microchess', '<b>Microchess</b>, the first chess program that was sold for a microcomputer. <code>P</code> lets it move. Yours is four digits and Enter: <code>6343</code> is from row 6, column 3 '
          'to row 4, column 3. <code>E</code> changes sides, <code>C</code> sets the board up, <code>Q</code> leaves. It thinks for about a minute. Copyright 1976 Peter Jennings, benlo.com, under the MIT licence.'),
         *((f'C100R\r{file}\r{at}R\r{more}', name, info) for file, at, more, name, info in (
             ('WORPLE', '300', 'N\r', 'WORPLE — a word in six guesses', '<b>Worple,</b> by Jeff Jetton, 2022. Type a word of five letters. <code>*</code>: right, and in the right place. <code>?</code>: elsewhere in the word. It fits in an Apple 1 with 4K.'),
             ('FARM', '300', '', 'FARM — the Abandoned Farmhouse Adventure', '<b>The Abandoned Farmhouse Adventure,</b> by Jeff Tranter, 2012. ' + ADVENTURE),
             ('CASTLE', '300', '', "CASTLE — Skye's Castle Adventure", "<b>Skye's Castle Adventure,</b> by Jeff Tranter, 2015. " + ADVENTURE),
             ('PRISONER', '300', '', 'PRISONER — escape from the Village', '<b>The Prisoner Adventure,</b> by Jeff Tranter, 2022. ' + ADVENTURE),
             ('BUNKER', '300', '', "BUNKER — Daniel's Diefenbunker Adventure", '<b>The Diefenbunker Adventure,</b> by Jeff Tranter, 2026. ' + ADVENTURE),
             ('YUM', '300', '', 'YUM — five dice, twelve rounds', '<b>Yum,</b> by Jeff Tranter, 2012: a dice game much like Yahtzee, for up to three players, and any of them can be the computer. Type the dice that you want to roll again, such as <code>1 1 4</code>. <code>D</code> shows the dice, <code>S</code> the score, and Return alone keeps what you have.'),
             ('MANDEL65', '280', ' ', 'MANDEL65 — the Mandelbrot set, closer and closer', '<b>Mandelbrot 65,</b> by Fred Stark, 2024. It draws the set and then goes closer, to a place by chance. A key goes on to the next picture. Reset ends it.'))),
         ('C100R\r\r', 'What is on the card', 'The card\'s own program is at <code>$C100</code>, where an Apple 1 had its cassette interface. At its <code>*</code>, Enter alone lists the files.')]
# The KIM-1's: the keys, as the panel has them, a word for the list, and the line under the screen. A ? waits until the tape is in.
# Tape number 01 is loaded by AD 17F9 DA 01 AD 1873 GO, and then AD 0200 GO starts it: docs/kim1.md
TAPE = 'N17F9V%sN1873G?'
KIM = [('N0200VE6+F9+20+1F+1F+4C+00+02N0200G', 'A first program: it counts', '', '<b>Eight bytes,</b> typed in at <code>0200</code> and started: it counts in the last two digits, 300 times a second. <code>S</code> stops it and shows where, <code>G</code> goes on. '
        'Then <code>S</code>, <code>R</code> for one step at a time, and <code>G</code> for each step.'),
       (TAPE % '01' + 'N0200G', 'Lunar Lander', '01LANDER.PTP', '<b>Lunar Lander,</b> by Jim Butterfield. The height, and how fast you fall. <code>1</code> to <code>9</code> is the thrust, and 5 holds the speed. <code>0</code> puts the motor out for good. '
        '<code>F</code> shows the fuel, <code>A</code> the height. Land at 5 or less. <code>G</code> is a new flight.'),
       (TAPE % '02' + 'N0305G', 'Hunt the Wumpus', '02WUMPUS.PTP', '<b>Wumpus,</b> by Stan Ockers, after Gregory Yob. 16 rooms, 0 to F, and the digits say in running letters which one you are in and where its four tunnels go. Press the room to go to. '
        'To throw one of your three cans of gas, <code>P</code> and the room. Two pits, two rooms with bats.'),
       (TAPE % '03' + 'N0200G', 'Asteroid', '03ASTERO.PTP', '<b>Asteroid,</b> by Stan Ockers. You are the short line at the bottom that blinks, and the rocks fall. <code>0</code> goes left and <code>3</code> right: hold the key for a moment. When you are hit, the number says how far you came.'),
       (TAPE % '04' + 'N0200G', 'Farmer Brown', '04FARMER.PTP', '<b>Farmer Brown,</b> by Jim Butterfield. Animals come for your corn. Call each by its letter once all of it is in sight: <code>A</code>nt, <code>B</code>ird, <code>C</code>ow, <code>D</code>og, <code>E</code>lephant, <code>F</code>ox.'),
       (TAPE % '05' + 'N0200G', 'Blackjack', '05BLACKJ.PTP', '<b>Blackjack,</b> by Jim Butterfield. It asks <code>BET?</code> beside your money: <code>1</code> to <code>9</code>. Then <code>3</code> is a third card, <code>4</code> a fourth, <code>5</code> a fifth, and <code>0</code> no more. '
        'A is an ace, and F ten or a face card. It wants a second after the deal before it hears a key.'),
       (TAPE % '06' + 'N0200G', 'Bagels', '06BAGELS.PTP', '<b>Bagels,</b> by Jim Butterfield. It has chosen four letters, A to F. Guess: the last two digits say how many are right and in their place, and how many are right but elsewhere. Ten guesses.'),
       (TAPE % '07' + 'N0200G', 'Horserace', '07HORSES.PTP', '<b>Horserace,</b> by Chuck Eaton. Three short lines run eight laps, from left to right. The whips: <code>P</code> for Prince Charming at the top, <code>C</code> for Colorado Cowboy, <code>4</code> for Irish Rair at the bottom. Too much of it tires them.'),
       (TAPE % '08' + 'N0200G', 'Bandit', '08BANDIT.PTP', '<b>Bandit,</b> by Jim Butterfield. The wheels are on the left, and your 25 dollars on the right. Any key spins, for one of them. Three bars pay 15.'),
       (TAPE % '09' + 'N0000G', 'Microsoft BASIC, on the terminal', '09BASIC.PTP', "<b>Microsoft's BASIC</b> of 1978, as a KIM-1 had it. It is off the card in four seconds, and talks to the terminal. It asks three things: Enter, Enter and <code>Y</code> will do. "
        '<code>SAVE 20</code> puts a program on the card as number 20, and <code>LOAD 20</code> gets it. Both go by the monitor: when it says <code>0000</code>, press <code>G</code>.')]
def petfalls_terms():
    """The licence of petfall, which has to go along with it wherever it goes"""
    text = open(os.path.join(places.PET, 'petfall', 'LICENSE')).read()
    return '<br>'.join(' '.join(html.escape(part).split()) for part in text.strip().split('\n\n'))


# The PET's programs on the card: the file, its name, what it is, how it is used, and its keys on a phone
PET = [('LIFE', "LIFE — Conway's game, in the 6502's own code", "<b>LIFE,</b> by Robb Bates for the PET on his B8SIC. Space starts afresh, and Ctrl-C ends it.", [[], []]),
       ('CATCH', 'CATCH — stars fall, a basket waits', '<b>CATCH,</b> by Robb Bates. <code>4</code> and <code>6</code> move the basket. Ten that are missed end it.', [[], []]),
       ('MAZE', 'MAZE — two signs and chance', '<b>MAZE:</b> one line of BASIC, and it never ends. Ctrl-C stops it, and <code>list</code> shows it.', [[], []]),
       ('CLOCK', "CLOCK — the PET's own clock", "<b>CLOCK</b> shows <code>TI$</code>, which a PET counts by itself, 60 times a second. Type the time first, six digits: <code>093000</code>.", [[], []]),
       ('SIGNS', 'SIGNS — all that a PET can draw', '<b>SIGNS:</b> the 128 that a PET has, and each in reverse. <code>2</code> shows its second set, with small letters, and <code>1</code> the first.', [[], []]),
       ('POKER', 'POKER — with real cards', '<b>POKER,</b> for one. <code>1</code> to <code>5</code> say which cards you keep, and Enter changes the others. What a PET\'s signs were made for.', [[], []]),
       ('PETFALL', 'PETFALL — down the pit, by Rafael Ostertag', '<b>petfall,</b> copyright 2020 Rafael Ostertag. Any key starts it, <code>a</code> and <code>d</code> steer, and the walls are hard. '
        '<details><summary>Its licence</summary>' + petfalls_terms() + '</details>', [[], ['a d', 'q Spc']])]
# What is typed at CP/M-65's prompt: the command, its name, what is said, and its keys on a phone
CPM65 = [('DIR\r', 'DIR — the files on the drive', 'Every file on the drive. <code>LS</code> says how long each is, too, and <code>STAT</code> how much room is left.', [[], []]),
         ('ATBASIC\r', 'ATBASIC — a BASIC', "<b>Altirra BASIC</b> by Avery Lee, for which Atari's was the model. <code>SAVE \"NAME.BAS\"</code> and <code>LOAD \"NAME.BAS\"</code> use the card, and <code>DOS</code> leaves it.", [[], []]),
         ('LBFORTH TRIANGLE.FRT\r', 'LBFORTH — a Forth, and a triangle of stars', '<b>lbForth</b> by Leif Bruder and Henrik Löfgren. Try <code>7 DUP * .</code>, and <code>BYE</code> leaves it.', [[], []]),
         ('ASM HELLO.ASM H.COM\rH\r', 'ASM — a program is assembled, and run', 'The assembler runs on the 6502 itself, and takes some 7 seconds. <code>TYPE HELLO.ASM</code> shows what it read.', [[], []]),
         ('PINT PASC.OBB HELLO.PAS H.OBP\rPLOAD H.OBP H.OBB\rPINT H.OBB\r', 'PINT — Pascal: compiled, and run', '<b>Pascal-M</b> by Niklaus Wirth, Mark Rustad and Hans Otten. It takes some 20 seconds. <code>TYPE HELLO.PAS</code> shows the program.', [[], []]),
         ('DS HELLO.ASM\r', "DS — DwarfStar, an editor with WordStar's keys", '<b>DwarfStar</b> by Ivo van Poorten. The arrow keys move. <code>Ctrl-K S</code> saves, and <code>Ctrl-K Q</code> leaves. <code>DS DS.TXT</code> has all of its keys.', [[], []]),
         ('LIFE\r', "LIFE — Conway's game", '<b>LIFE</b> by Henrik Löfgren. <code>W A S D</code> move, <code>T</code> puts a cell, <code>G</code> goes, and <code>Q</code> leaves.', [['. w .', 'a s d'], ['t g q']])]
# the benchmarks in the machine's own code: the key, the name, and what is said while it runs
BENCH = [('S', "BYTE's sieve, ten times", "<b>BYTE's sieve</b> of September 1981: 8,191 flags, ten times round. In machine code a 1 MHz 6502 took 13.9 seconds, and a 4 MHz Z80 6.8."),
         ('M', 'The Mandelbrot set', "<b>The Mandelbrot set,</b> 78 x 22: B8Script's picture, to the character. In B8Script it takes 4.5 seconds."),
         ('P', 'Pi to 100 digits', "<b>Pi,</b> by the spigot of Rabinowitz and Wagon: the digits come out one at a time. In B8Script it takes 10 seconds."),
         *((str(i), f'Rugg and Feldman {i}, 100 times', f"<b>Rugg and Feldman's benchmark {i}</b> of 1977, a hundred times. They were made for BASICs: here it is machine code, and a sum is a call of a routine.") for i in range(1, 8))]
APPLE_B8S = ['SIEVE', 'PI', 'MANDEL', 'WUMPUS', 'SUPERTRK', 'MERCHANT', 'ROBOTS', 'G2048']
BASICS = 'in BASIC, for a Tiny BASIC that is itself a B8Script program, which CP/M runs: three languages deep. The listing comes off the drive as if somebody typed it, which takes %s, and then it runs. Answer with a number and Return. Ctrl-C twice quickly leaves.'
LANDER = '<b>LANDER</b>, a moon landing ' + BASICS % 'a minute' + ' Touch down at a speed of 5 or less.'
TREK = '<b>TREK</b>, a small Star Trek ' + BASICS % 'three minutes'
# The Pascal programs in banks/languages/pascal/programs: a word for the list, how to use it, and its keys on a phone
START = 'It asks for a number to start with: another number, another game.'
TEGA = 'By Poya Lo, 2021.'
PASCAL = {
    'ACEYDUCEY': ('a card game', 'Two cards are dealt: bet that the next one falls between them. ' + START + ' A bet below 0 ends it. ' + TEGA, [[], NUMBERS]),
    'AMAZING': ('draws a maze', 'It asks for rows and columns: <code>20 20</code> is the largest. ' + START + ' ' + TEGA, [[], NUMBERS]),
    'ANKA': ('mancala, against the computer', 'Return starts the game with 6 pits a side. Yours is the lower row: answer with a pit, 1 to 6 from the left, and 0 gives up. ' + START + ' ' + TEGA, [[], NUMBERS]),
    'BAA': ('guess three digits', 'A: right, and in the right place. B: right, but elsewhere. ' + START + ' Return alone ends it. ' + TEGA, [[], NUMBERS]),
    'BASEBALL': ('nine innings, told play by play', 'It asks for a number, 0 to 999, and each one is another game. Then lean back: Ctrl-S holds the screen, and lets it go on. ' + TEGA.replace('2021', '2025'), [[], NUMBERS]),
    'BAT': ('who takes the last one?', 'Take 1 to 3 objects. Who takes the last one wins. ' + START + ' Return alone ends it. ' + TEGA, [[], NUMBERS]),
    'BLACKJACK': ('for one to seven players', 'H is another card, S stands, D doubles the bet, and P splits a pair. ' + START + ' Return alone for a bet ends it. ' + TEGA.replace('2021', '2023'), [['h s', 'd p'], NUMBERS]),
    'QUEENS': ('eight queens on a chessboard', 'It draws the first of the 92 ways and lists them all, in eight seconds. Ctrl-S holds the screen, and lets it go on.', [[], []]),
    'LIFE': ("Conway's Life", 'It asks how many turns: a number, and Return.', [[], NUMBERS]),
    'WORDS': ('counts the words of a text', 'It asks for a text file: <code>#10:WORDS.TEXT</code> is the program itself. The words are kept in a tree, with pointers.', [[], []]),
    'SIEVE': ("BYTE's sieve, ten turns", 'The benchmark of September 1981. It takes a minute.', [[], []]),
    'BENCH': ('how fast is each thing?', "Rugg and Feldman's seven benchmarks in Pascal, and five more. Eighteen seconds.", [[], []]),
}
# what the texts say of the web player's own buttons, which are not here
# FLEX's own commands, from its drive 0, typed at its prompt: the keys, a word for the list, and the line under the screen.
# Drive 1 comes as an empty disk to try them on, and drive 2 with the free programs of banks/computers/flex/software/free/
FLEX = [('CAT\r', 'CAT — the files on drive 0', '<b>CAT</b> lists a drive: <code>CAT 1</code> is drive 1, and <code>CAT 0 .CMD</code> only the commands. After 22 lines FLEX waits: Esc goes on, Enter stops.'),
        ('BUILD 1.HELLO.TXT\rHELLO FROM FLEX\rON THE VMH11\r#\rLIST 1.HELLO.TXT\r', 'BUILD — a text file on drive 1, and LIST it',
         '<b>BUILD</b> makes a text file of the lines typed, up to one that is <code>#</code> alone. <b>LIST</b> shows a text file.'),
        ('COPY 0 1\rCAT 1\r', 'COPY — every file of drive 0 to drive 1', '<b>COPY</b> copies a whole drive, or one file: <code>COPY 0.CAT.CMD 1.CAT.CMD</code>.'),
        ('DELETE 1.HELLO.TXT\rYY', 'DELETE — a file off drive 1', '<b>DELETE</b> asks twice whether you mean it, and Y answers each time.'),
        ('DATE\r', 'DATE — the date FLEX was given', '<b>DATE</b> alone says the date that you gave when FLEX started; <code>DATE 12,31,26</code> changes it.'),
        ('CAT 2\r', 'CAT 2 — the free programs on drive 2', '<b>Drive 2</b> has three programs whose authors let them be passed on: Small C, SWEEP and a small Kermit.'),
        ('2.SWEEP\r', 'SWEEP — a file manager, from drive 2', '<b>SWEEP</b> (C. G. Butcher, 1985) copies, deletes, renames and shows files from one menu. The space bar steps through the files, and X goes back to FLEX.'),
        ('ASN\r', 'ASN — which drive is which', '<b>ASN</b> says which drive FLEX loads commands from and which it works on: <code>ASN W=1</code> makes drive 1 the working one.')]
NOT_HERE = [r' Keep Checked on\.', r' \(in the web player, turn on Checked\)', r' How it works\.']


def read(*path):
    with open(os.path.join(ROOT, *path), encoding='utf-8') as f:
        return f.read()


def under_cpm(b8s, name, clone):
    """The word for the list and the line of how to use it, for a B8Script program on CP/M's drive D:."""
    item = b8s.get(name + '.B8S')
    if item:
        return item['name'].replace(' — ', ' — ', 1), item['info']
    # the two that read and write CP/M's files are not in the web player: the table in programs/README.md has them
    row = re.search(r'\| `cpm/%s\.B8S` \| \*\*(.+?)\*\*:? ?(.+?) \| (.+?) \|' % name, read(os.path.abspath(clone), 'programs', 'README.md'))
    text = re.sub(r'`([^`]+)`', r'<code>\1</code>', f'<b>{row[1]}</b>: {row[2]} <i>{row[3]}</i>')
    return f'{name} — {row[2].split(":")[0].rstrip(".").lower()}', text


def volumes(clone):
    """The p-System's part of the page's card: [[first sector, bytes, deflated, in base64]], one for each volume.
    WORK: is empty, so that a new page never comes between somebody and what they wrote there."""
    psystem.day = (2026, 12, 29)                        # (the same page from the same files, on any day)
    card, out = cardfile.Card(), []
    units = {unit: psystem.Volume(card, unit) for unit in (4, 5, 9, 10)}
    for unit, name in ((4, 'mended.vol'), (5, 'utility.vol')):
        units[unit].load(open(os.path.join(places.PSYSTEM, name), 'rb').read())
    units[9].format('WORK')
    units[10].format('PROGS', 512)
    for name in PASCAL:
        for file in (name + '.TEXT', name + '.CODE'):   # (the second is what tools/test_pascal.py had the compiler make of the first)
            units[10].add(file, open(os.path.join(places.programs('pascal'), file), 'rb').read())
    for name in ('UCSD', 'MILLER'):                     # the terms go with every copy
        units[10].add(name + '.TEXT', open(os.path.join(places.PSYSTEM, f'LICENSE-{name}.txt'), 'rb').read())
    units[10].add('TEGA.TEXT', open(os.path.join(places.programs('pascal'), 'TEGA.TXT'), 'rb').read())
    for volume in units.values():
        first = volume.first
        last = max(n for n, s in card.sectors.items() if first <= n < first + psystem.APART and any(s))
        out.append([first, packed(card.get(first, last + 1 - first))])
    # and FLEX's drives 0 to 2: the system disk, with B8Script on it, an empty one, and the free programs (banks/computers/flex/software/free/)
    for d, disk in enumerate((build_flex.system_disk(os.path.abspath(clone), date=DAY, own=False), flexdisk.new(80, 72, 'WORK', date=DAY),
                              build_flex.free_disk(date=DAY))):
        out.append([flexdisk.CARD_FIRST + d * flexdisk.CARD_DRIVE, packed(bytes(disk.d))])
    # and the PDP-8's drive 0: DEC's OS/8, and three programs of ours
    out.append([os8.FIRST, packed(os8.load(os.path.join(places.PDP8, 'os8.rk05.gz')))])
    # and Elf/OS's disk
    out.append([elfos.FIRST, packed(gzip.open(os.path.join(places.ELF, 'elfos.disk.gz')).read().rstrip(b'\0'))])
    return out


# Our programs for the ELF, and the Studio II's games. Picking one goes through the ROM's menu and its list, presses the key before the name, and G
ELF_HOW = ' <code>S</code> stops it, and <code>G</code> runs it again.'
ELF = [('JUPITER.ELF', 'Jupiter — a picture', 'A picture of 64 by 32 dots, which is 256 bytes, and the program only shows them.'),
       ('SHIP.ELF', 'Ship — a picture that moves', 'The picture is the page of memory that the program is in. So the dots at the top are the program itself, and below it flies a ship.'),
       ('BLINK.ELF', 'Blink — the lamp', 'The lamp goes on and off. It is 15 bytes, so type it in yourself: <code>docs/elf.md</code> shows how.'),
       ('COUNT.ELF', 'Count — 00 to 99 on the two digits', 'The two digits count.'),
       ('ADD.ELF', 'Add — it adds up what you type', 'Type two keys and Enter, <code>12</code> and then <code>34</code>. The digits show the sum so far, in hex.'),
       ('CATCH.ELF', 'Catch — a game on two digits', 'The left digit stands still, and the right one runs. Press Enter when they are the same: then the lamp lights, and it runs faster. When you miss, the digits say how many you caught. Enter begins again.')]
# Five of the names are ours. His .txt beside each one says how it is played
STUDIO = [('BUCKETS.ST2', 'Bucket Brigade', '<code>0</code> starts, and the arrows left and right move the buckets under the bombs.'),
          ('COMBAT.ST2', 'Combat — for two', "<code>G?</code> asks for a number: try <code>000</code>, <code>020</code> or <code>128</code>, and <code>V</code> starts. The left player turns with 4 and 6, drives with 2 and 8, and fires with 0; the right one does it with "
           "<code>A D W X</code> and <code>V</code>. Nine hits win."),
          ('DOTEATER.ST2', 'Dot Eater', '<code>0</code> starts, and the arrows choose where he turns next.'),
          ('FUELRUN.ST2', 'Fuel Run', '<code>G?</code>: 2 is easy, 4 medium, 6 hard. Then <code>6</code> starts each level. Up and down, left is the brake, and the space bar fires; with the brake on it drops a bomb. Shoot the fuel dumps to refuel.'),
          ('HOCKEY.ST2', 'Hockey — for two', 'Pick <code>1</code> to <code>4</code>: hockey, soccer, pong or squash, and then <code>8</code> easy or <code>9</code> hard. The left player has 2 and 8, the right one <code>W</code> and <code>X</code>. The space bar serves.'),
          ('INVADERS.ST2', 'Invaders', 'The arrows, and the space bar fires. <code>0</code> starts again.'),
          ('ROBOTS.ST2', 'Robot Rooms', '<code>5</code> starts each level. The digits around 5 walk, in eight directions, and <code>V</code> fires.'),
          ('ROCKS.ST2', 'Space Rocks', '<code>5</code> starts each level. The arrows left and right turn, up moves, and the space bar fires.')]
STUDIO_HOW = ' By Paul Robson. The digits are the left pad, and <code>Q W E A S D Z X C V</code> the right. <code>G</code> starts again, <code>L</code> is the list.'
# What is typed at Elf/OS's prompt
ELFOS = [('dir\r', 'dir — the folders on the disk', '<b>dir</b> lists a folder: a name with a <code>/</code> behind it is a folder itself. <code>dir bin/</code> looks into one, and <code>chdir basic</code> goes there.'),
         ('dir bin/\r', 'dir bin/ — the programs', 'Every name here is a program: type it, and it runs.'),
         ('basic\r', "basic — Mike Riley's Rc/Basic", 'A line with a number is kept, and <code>RUN</code> runs them. <code>LIST</code>, <code>SAVE "NAME"</code>, <code>LOAD "NAME"</code>, and <code>BYE</code> leaves. Whole numbers only.'),
         ('forth\r', 'forth — Rc/Forth', 'Try <code>: SQ DUP * ;</code> and then <code>7 SQ .</code> <code>WORDS</code> shows what it knows, and <code>BYE</code> leaves.'),
         ('basic\rload "/basic/lander"\rrun\r', 'basic — land on the moon', "Ours. Each second you say how much fuel to burn, 0 to 9. Two units hold you where you are. <code>BYE</code> leaves BASIC. <code>primes</code> and <code>guess</code> are there too."),
         ('forth\rLOAD /forth/NUMBERS\rTREE\r', 'forth — a tree', 'Ours: <code>FIB</code> and <code>48 36 GCD .</code> are in it too. <code>SEE TREE</code> shows how it goes.'),
         ('lisp\rload /lisp/LISTS\r', 'lisp — Rc/Lisp, with lists', "Try <code>(sum '(1 2 3 4))</code> and <code>(app '(a b) '(c d))</code>. <code>bye</code> leaves."),
         ('pilot /pilot/quiz.plt\r', 'pilot — a quiz on the 1802', 'Pilot was made for lessons: it asks, looks at the answer, and goes on from there. <code>type pilot/quiz.plt</code> shows how.'),
         ('edit my.txt\ri\r', 'edit — write a text', 'Type lines, and Ctrl-C ends that. Then <code>1,9p</code> shows them, <code>2i</code> and a text puts one in front of line 2, <code>s</code> saves, and <code>q</code> leaves.'),
         ('chdir /asm/\rasm squares\rsquares\r', "asm — the 1802's own language", '<b>asm</b> makes a program of <code>squares.asm</code>, and then its name runs it. <code>type squares.asm</code> shows it.')]


# What is typed at OS/8's dot
OS8 = [('DIR\r', 'DIR — the files on DSK:', '<b>DIR</b> lists a directory. DSK: is the second half of the disk, with the programs that you can try and those that you write.'),
       ('DIR SYS:\r', 'DIR SYS: — the system itself', "SYS: is the first half of the disk: OS/8, its compilers and all its programs. <code>.SV</code> is a program that is ready to run: <code>R</code> and its name."),
       ('HELP\r', "HELP — DEC's own help", '<b>HELP</b> says what it can help with. <code>HELP DIR</code> has all about DIR. Ctrl-S stops the screen, and Ctrl-Q goes on.'),
       ('TYPE HELLO.FT\r', 'TYPE HELLO.FT — a FORTRAN program on the screen', 'Here is what the next one of the list compiles.'),
       ('EXE HELLO.FT\r', 'EXE HELLO.FT — FORTRAN IV: compile it, link it, run it', '<b>EXE</b> looks at the ending, and calls the compiler, the loader and the program one after the other. It takes some 13 seconds.'),
       ('EXE HELLO.PA\r', "EXE HELLO.PA — the PDP-8's own language", "PAL8 assembles it. <code>TYPE HELLO.PA</code> shows it, with a word on every line of it."),
       ('R BASIC\rOLD\rHELLO.BA\rRUN\r', 'R BASIC — a program with square roots', '<b>BASIC</b> asks <code>NEW OR OLD</code>. The page has answered OLD, and typed the name. <code>LIST</code> shows the program, a line with a number changes it, and <code>BYE</code> leaves. A program needs an END line.'),
       ('EXE CLASH.BN\r\nBM\r\nPB\r', 'EXE CLASH.BN — chess, against a program of 2026', '<b>Clash,</b> by Chris Peters. You are white: type a move such as <code>E2E4</code>. Its first moves come from a book, and later ones take some 20 seconds. <code>TM</code> makes it think longer, <code>KB</code> shows what it thinks, <code>RE</code> starts again, and Ctrl-C leaves.'),
       ('R E8\r', 'R E8 — a screen editor in the manner of EMACS', '<b>E8,</b> by Bill Silver, 2020. Type a program, and Ctrl-X Ctrl-S saves it: call it <code>GAME.BA</code>. Ctrl-X Ctrl-F opens another, and Ctrl-Z leaves. Then <code>EXE GAME.BA</code> runs it.'),
       ('R TECO\r', 'R TECO — the editor that EMACS grew out of', "<b>TECO</b> shows a <code>*</code>. Try <code>IHELLO</code> and Escape, then <code>HT</code>, and Escape twice: it types the whole text. Ctrl-C at the <code>*</code> leaves."),
       ('SET TTY WIDTH=80\r', 'SET TTY WIDTH=80', 'OS/8 breaks a line at 72 characters, as a Teletype did. This lets it use the whole screen, and it stays so on the disk.')]


# Fifteen games of 101 BASIC Computer Games, on the PDP-8's disk: banks/computers/pdp8/software/games
OS8_GAMES = [
    ('SPACWR', 'Star Trek, the first one', 'It takes half a minute to start. Commands are numbers: <code>1</code> looks around, <code>2</code> further, <code>0</code> sets a course from 1 to 9 and a speed, <code>3</code> fires phasers, <code>4</code> torpedoes, <code>5</code> is for the shields. <code>8</code> is a new galaxy, and <code>9</code> lists them all. By Mike Mayfield.'),
    ('KING', 'rule an island for eight years', 'Sell land, feed your countrymen, plant, and fight pollution. They will not stand for much. By James A. Storer.'),
    ('ROCKET', 'land on the Moon', 'Every 10 seconds, how much fuel to burn: 0, or 8 to 200 pounds a second. By Jim Storer, who was at high school then.'),
    ('ROCKT1', 'the last 500 feet to the Moon', 'A burn for each second, and a plot of how you fall. By Eric Peters of DEC.'),
    ('BLKJAC', 'blackjack, by the rules of Las Vegas', '<code>0</code> is no card, <code>1</code> a card, <code>2</code> doubles the bet, <code>3</code> splits a pair.'),
    ('POKER', 'poker against the computer', 'A bet of <code>0</code> gives up, and <code>.5</code> passes. By A. Christopher Hall.'),
    ('CHECKR', 'checkers, and it begins', 'You are O. A place is two numbers, <code>1,1</code> at the bottom left: first from where, and then to where. By Alan J. Segal.'),
    ('WAR', 'the card game', 'You turn a card and it turns one. Answer <code>YES</code> to go on.'),
    ('WAR2', 'an army, a navy and an air force', 'Share out 72,000 men with commas: <code>40000,20000,12000</code>. Then attack. By Bob Dores.'),
    ('FOOTBL', 'American football against the computer', 'Answer <code>1</code> to the first question for its rules.'),
    ('FOTBAL', 'American football for two', 'Each gets a list of 20 plays in an order of his own. By Raymond W. Miseyka.'),
    ('HOCKEY', 'ice hockey against Cornell', 'Three shots: <code>1</code> slap, <code>2</code> flick, <code>3</code> wrist. By Charles Buttrey.'),
    ('LIFE2', "Conway's Life for two", 'Each puts three pieces on a board of 5 by 5, such as <code>2,3</code>, and one more after each turn. By Brian Wyvill.'),
    ('BINGO', 'bingo', 'It plays your card as well as its own.'),
    ('WEKDAY', 'what day were you born on?', 'Dates with commas: <code>12,30,2026</code>. And it knows how long you have slept since. By Tom Kloos.'),
]


# What is typed at Unix's prompt, in the same three parts. A \n in it: the page waits for the next prompt there. Only what we type is here: nothing of Unix is on the page
UNIX = [('', 'Start Unix, and log in', '<b>Unix starts,</b> and the page types <code>rkmx</code> and <code>root</code> for you. It takes half a minute. <b>Before you close the page type <code>sync</code>.</b>'),
        ('ls -l /bin\r', 'ls -l /bin — its commands', '<b>ls</b> lists a directory, and <code>-l</code> says all about each file. <code>chdir</code> goes to another: it was not <code>cd</code> yet.'),
        ('stty erase \b\r', 'Backspace takes back a character', 'In this Unix <code>#</code> takes back a character, for it was made for teletypes. <b>stty</b> gives that work to the Backspace key, until you log out.'),
        ('ed\ra\rmain()\r{\r\tprintf("hello, world\\n");\r}\r.\rw hello.c\rq\r\ncc hello.c\r\na.out\r', 'A program in C: hello, world',
         '<b>ed</b> takes the text, <b>cc</b> compiles it, and <b>a.out</b> is what it made. That takes 45 seconds.'),
        ('bas\r10 for i=1 5\r20 print i " " i/7 " " exp(i) " " sqr(i)\r30 next\rrun\r', "bas — Unix's BASIC, with decimals",
         'This PDP-11 has no instructions for decimals: each one traps, and a library in <b>bas</b> does it. Type <code>done</code> to leave it.'),
        ('dc\r2 200^p\r', 'dc — 2 to the 200th', '<b>dc</b> works with numbers of any length, and what you do comes after them: <code>3 4+p</code>. Type <code>q</code> to leave it.'),
        ('cal 9 1752\r', 'cal — September 1752', '<b>cal</b> prints a month or a year. In this one Britain lost eleven days.'),
        ('/usr/games/chess\r', 'chess — of 1973', "Type a move as <code>p-k4</code>, and an empty line to see the board. Delete, or Stop, ends it. It thinks for minutes, and its manual warns: use it too much and it goes away."),
        ('/etc/mount /dev/rk1 /mnt\r\nls /mnt\r', 'mount — the disk on drive 1', '<b>mount</b> puts the disk on drive 1 at <code>/mnt</code>: with <code>tape2.bin</code> there, the sources. <code>/etc/umount /dev/rk1</code> takes it off again, and only one can be on at a time.'),
        ('sync\r', 'sync — before you close the page', '<b>sync</b> writes on the disk what Unix has not written yet. This browser keeps it a second later.')]
DAY = (12, 29, 26)                                      # the date on the FLEX disks: the same page from the same files, on any day


def packed(data):
    pack = zlib.compressobj(9, zlib.DEFLATED, -15)
    return base64.b64encode(pack.compress(data) + pack.flush()).decode()


def forth_files():
    """What goes on the card for Forth: the programs, and the words that did not fit in its ROM."""
    for folder in (places.programs('forth'), os.path.join(places.folder('forth'), 'library')):
        for name in sorted(os.listdir(folder)):
            if name.endswith('.FTH'):
                yield name, open(os.path.join(folder, name), 'rb').read()


def smalltalk_files():
    """What goes on the card for Smalltalk: its library, and the programs. (Lines end in CR and LF on the card)"""
    yield 'LIBRARY.IM', open(os.path.join(places.folder('smalltalk'), 'LIBRARY.IM'), 'rb').read()
    for folder, _, names in os.walk(places.programs('smalltalk')):          # (Blackjack has a folder of its own, with its licence)
        for name in sorted(n for n in names if n.endswith('.ST')):
            yield name, open(os.path.join(folder, name), 'rb').read().replace(b'\r', b'').replace(b'\n', b'\r\n')


def built_card(clone):
    """CP/M's part of the page's card, as {packed: [[first sector, bytes, deflated and in base64]], fill: [[first, how many, the byte]]}:
    only the sectors that hold something, and the empty directories, which are all $E5, by their numbers alone."""
    sectors = {n: bytes(s) for n, s in build_cpm.card(os.path.abspath(clone), z80=True).sectors.items() if n >= cardfile.CPM_FIRST}
    six = cardfile.Card()                               # and CP/M-65, one drive's length before drive A:
    cpm65.put(six)
    sectors.update((n, bytes(s)) for n, s in six.sectors.items())
    runs, fill = [], []
    for n in sorted(sectors):
        if sectors[n] == b'\xE5' * 512:
            if fill and fill[-1][0] + fill[-1][1] == n:
                fill[-1][1] += 1
            else:
                fill.append([n, 1, 0xE5])
        elif runs and runs[-1][0] + len(runs[-1][1]) // 512 == n:
            runs[-1][1] += sectors[n]
        else:
            runs.append([n, bytearray(sectors[n])])
    return {'fill': fill, 'packed': [[n, packed(bytes(data))] for n, data in runs] + volumes(clone)}


def user_at():
    """Where CP/M keeps the user area that one is in: a cell of the BDOS."""
    source = open(os.path.join(places.CPM, 'bdos.asm'), encoding='latin-1').read()
    return assemble(f'origin\tequ\t{cardfile.BDOS}\n' + source, {'origin': 1})[2]['usrcode']


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--clone', required=True)
    args = ap.parse_args()

    player = read(os.path.abspath(args.clone), 'web', 'b8script.html')
    groups = json.loads(re.search(r'<script id="progs" type="application/json">(.*?)</script>', player, re.S).group(1))
    for group in groups:
        for item in group['items']:
            del item['txt']
            for text in NOT_HERE:
                item['info'] = re.sub(text, '', item['info'])
            item['info'] = re.sub(r'\*(\w+)\*', r'<i>\1</i>', item['info'])
    basic = [{'id': f'basic/{name}.BAS', 'name': f'{name} — {tag}', 'file': f'{name}.BAS', 'basic': True,
              'info': f'<b>{name}</b>, in BASIC: {tag}. {how}', 'src': read(places.programs('basic'), name + '.BAS'), 'keys': keys}
             for name, (tag, how, keys) in BASIC.items()]
    groups.insert(1, {'group': 'BASIC programs', 'items': basic})
    # Ahl's games. The table in their readme has a line for each: the file, what it is, and how it goes
    games = re.findall(r'^\| `(\w+)\.BAS` \| (.*?) \| (.*?) \|$', read(places.AHL, 'README.md'), re.M)
    assert {f'{name}.BAS' for name, _, _ in games} == {file for file in os.listdir(places.AHL) if file.endswith('.BAS')}
    groups.insert(2, {'group': 'BASIC Computer Games, 1978', 'items': [
        {'id': f'ahl/{name}.BAS', 'name': f'{name} — {tag}', 'file': f'{name}.BAS', 'basic': True,
         'info': f'<b>{name}</b>, {tag}. {how} <i>Answer in capitals.</i>', 'src': read(places.AHL, name + '.BAS'), 'keys': [['Y E S', 'N O', ', Dot -'], NUMBERS]}
        for name, tag, how in games]})
    b8s = {item['file']: item for group in groups for item in group['items'] if 'basic' not in item}
    lisp = [{'id': f'lisp/{name}.LSP', 'name': f'{name} — {tag}', 'file': f'{name}.LSP', 'lisp': True,
             'info': f'<b>{name}</b>, in Lisp: {tag}. {how}', 'src': read(places.programs('lisp'), name + '.LSP') + start + '\n', 'start': start, 'keys': keys}
            for name, (tag, how, start, keys) in LISP.items()]
    prolog = [{'id': f'prolog/{name}.PL', 'name': f'{name} — {tag}', 'file': f'{name}.PL', 'prolog': True,
               'info': f'<b>{name}</b>, in Prolog: {tag}. {how}', 'src': read(places.programs('prolog'), name + '.PL'), 'keys': [['( )', '[ ]', '; ,'], ['. Ret']]}
              for name, (tag, how) in PROLOG.items()]
    ours = [{'id': f'cpm/{n}', 'name': f'{word} (D:B8SZ {os.path.basename(n)}.B8S)', 'keys': b8s[os.path.basename(n) + '.B8S']['keys'] if os.path.basename(n) + '.B8S' in b8s else [[], []],
             'cmd': f'D:\rB8SZ {os.path.basename(n)}.B8S\r', 'info': info}
            for n in build_cpm.PROGRAMS for word, info in [under_cpm(b8s, os.path.basename(n), args.clone)]]
    for name, word, info in (('LANDER', 'a moon landing', LANDER), ('TREK', 'a small Star Trek', TREK)):
        ours.append({'id': f'cpm/{name}', 'name': f'{name} — {word}, in Tiny BASIC (D:B8SZ BASIC.B8S {name}.BAS)', 'keys': [[], NUMBERS], 'cmd': f'D:\rB8SZ BASIC.B8S {name}.BAS\r', 'info': info})
    groups.append({'group': "CP/M's own programs", 'items': [{'id': f'cpm/{i}', 'name': name, 'cmd': cmd, 'info': info, 'keys': [[], []]}
                                                            for i, (cmd, name, info) in enumerate(CPM)]})
    groups.append({'group': 'B8Script programs and games, on drive D:', 'items': ours})
    z80 = [{'id': f'z80/{i}', 'name': name, 'cmd': cmd, 'info': info, 'keys': [[], []]} for i, (cmd, name, info) in enumerate(Z80)]
    groups.append({'group': 'BBC BASIC and more', 'items': z80})
    groups.append({'group': 'By other people, on drives B: and C:', 'items': [{'id': f'others/{i}', 'name': name, 'cmd': cmd, 'info': info, 'keys': [[], []]}
                                                                              for i, (cmd, name, info) in enumerate(OTHERS)]})
    lite = []
    for where in build_cpm.LITE:
        name = os.path.basename(where)
        word, info = under_cpm(b8s, name, args.clone)
        lite.append({'id': f'lite/{name}', 'name': f'{word} (D1:LITE {name}.B8S)', 'cmd': f'D:\rUSER 1\rLITE {name}.B8S\rG\r', 'info': info.replace(' Needs a checked build.', ''),
                     'keys': b8s[name + '.B8S']['keys'] if name + '.B8S' in b8s else [[], []]})
    groups.append({'group': 'B8Script Lite programs and games, on drive D:, user area 1', 'items': lite})
    groups.append({'group': 'Lisp programs', 'items': lisp})
    groups.append({'group': 'Prolog programs', 'items': prolog})
    forth = [{'id': f'forth/{name}', 'name': f'{name} — {tag}', 'file': f'{name}.FTH', 'forth': True, 'cmd': start, 'keys': keys, 'info': f'<b>{name}</b>, in Forth: {tag}. {how}'}
             for name, (tag, how, start, keys) in FORTH.items()]
    groups.append({'group': 'Forth programs', 'items': forth})
    groups.append({'group': 'Smalltalk programs', 'items': [
        {'id': f'smalltalk/{name}', 'name': f'{name} — {tag}', 'file': f'{name.split()[0]}.ST', 'smalltalk': True, 'cmd': start, 'keys': keys[0] if keys else [['stop'], ['other']], 'info': f'<b>{name}</b>, in Smalltalk: {tag}. {how}'}
        for name, (tag, how, start, *keys) in SMALLTALK.items()]})
    apple = [{'id': f'apple/{i}', 'name': name, 'cmd': cmd, 'info': info, 'keys': [['c', 'p', 'e', 'q'], NUMBERS] if name == 'Microchess' else [[], []], 'apple': True} for i, (cmd, name, info) in enumerate(APPLE)]
    games = [{'id': f'apple/{name}', 'name': b8s[name + '.B8S']['name'], 'cmd': 'C100R\rB8SCRIPT\rE003R\r', 'src': b8s[name + '.B8S']['src'], 'info': b8s[name + '.B8S']['info'],
              'keys': b8s[name + '.B8S']['keys'], 'apple': True} for name in APPLE_B8S]
    groups.append({'group': "Benchmarks in the machine's own code", 'items': [{'id': f'bench/{key}', 'name': name, 'cmd': key, 'info': info, 'keys': [['s', 'm', 'p'], ['1 2 3', '4 5 6', '7']], 'bench': True} for key, name, info in BENCH]})
    # the calculator's are the examples of its manual
    for layout, title in (('sci', 'With parentheses'), ('rpn', 'RPN'), ('pro', 'Whole numbers')):
        groups.append({'group': title, 'items': [
            {'id': f'calc/{i}', 'name': re.search(r'\*\*(.*?)[.,]?\*\*', what).group(1), 'cmd': keys, 'layout': at, 'keys': [[], []], 'calc': True,
             'info': re.sub(r'\*\*(.*?)\*\*', r'<b>\1</b>', re.sub('`(.*?)`', r'<code>\1</code>', what)) + f'. The keys: <code>{keys.replace(chr(13), "⏎").replace("&", "&amp;")}</code>, and the answer: {answer}.'}
            for i, (at, what, keys, answer) in enumerate(ref_calc.examples()) if at == layout]})
    groups.append({'group': 'The Apple 1', 'items': apple})
    groups.append({'group': 'B8Script programs, on the Apple 1', 'items': games})
    groups.append({'group': 'Eight games of The First Book of KIM, and more', 'items': [
        {'id': f'kim/{i}', 'name': name, 'cmd': cmd, 'file': file, 'info': info, 'keys': [[], []], 'kim': True, 'prints': 'BASIC' in name} for i, (cmd, name, file, info) in enumerate(KIM)]})
    groups.append({'group': 'The PET', 'items': [
        {'id': 'pet/on', 'name': 'BASIC, as it comes', 'cmd': '', 'file': '', 'keys': [[], []], 'pet': True, 'info': "<b>A Commodore PET,</b> and nothing typed yet. Small letters are the PET's. Try <code>print 2+2</code>."},
        {'id': 'pet/dir', 'name': 'What is on the card', 'cmd': 'load"$",8\rlist\r', 'file': '', 'keys': [[], []], 'pet': True, 'info': '<b>The directory</b> is a program to a PET: <code>load"$",8</code> loads it, and <code>list</code> shows it. The number is how many blocks of 254 bytes a file has.'},
        *({'id': f'pet/{name}', 'name': title, 'cmd': f'load"{name.lower()}",8\rrun\r', 'file': f'{name}.PRG', 'info': info, 'keys': keys, 'pet': True} for name, title, info, keys in PET)]})
    groups.append({'group': 'CP/M-65', 'items': [{'id': f'c65/{i}', 'name': name, 'cmd': cmd, 'info': info, 'keys': keys, 'c65': True} for i, (cmd, name, info, keys) in enumerate(CPM65)]})
    groups.append({'group': 'Pascal programs', 'items': [
        {'id': f'pascal/{name}', 'name': f'{name} — {tag}', 'cmd': f'X#10:{name}\r', 'pascal': True, 'keys': keys,
         'info': f'<b>{name}</b>, in Pascal: {tag}. {how} To look at it, and change it: <code>F</code> <code>G</code> <code>#10:{name}</code>, then <code>Q</code> <code>E</code>. <code>R</code> compiles what you made of it, and runs that.'}
        for name, (tag, how, keys) in PASCAL.items()]})
    groups.append({'group': "FLEX's own commands", 'items': [{'id': f'flex/{i}', 'name': name, 'cmd': cmd, 'info': info, 'keys': [[], []], 'flex': True}
                                                            for i, (cmd, name, info) in enumerate(FLEX)]})
    under = [os.path.basename(p) for p in build_flex.programs(os.path.abspath(args.clone))]
    groups.append({'group': 'B8Script programs and games, under FLEX', 'items': [
        {'id': f'flex/{name}', 'name': f"{b8s[name + '.B8S']['name']} (B8S {name})", 'cmd': f'B8S {name}\r',
         'info': b8s[name + '.B8S']['info'], 'keys': b8s[name + '.B8S']['keys'], 'flex': True}
        for name in under if name + '.B8S' in b8s]})
    groups.append({'group': 'Typed at its prompt, once it is logged in', 'items': [{'id': f'unix/{i}', 'name': name, 'cmd': cmd, 'info': info, 'keys': [[], []], 'unix': True}
                                                                                   for i, (cmd, name, info) in enumerate(UNIX)]})
    groups.append({'group': "Typed at OS/8's dot", 'items': [{'id': f'os8/{i}', 'name': name, 'cmd': cmd, 'info': info, 'keys': [[], []], 'os8': True}
                                                            for i, (cmd, name, info) in enumerate(OS8)]})
    groups.append({'group': 'The ELF: small programs of ours', 'items': [{'id': f'elf/{file}', 'name': name, 'cmd': '', 'file': file, 'info': f'<b>{name}.</b> {info}{ELF_HOW}', 'keys': [[], []], 'elf': True}
                                                                        for file, name, info in ELF]})
    groups.append({'group': 'The Studio II: games by Paul Robson', 'items': [{'id': f'elf/{file}', 'name': name, 'cmd': '', 'file': file, 'info': f'<b>{name}.</b> {info}{STUDIO_HOW}', 'keys': [[], []], 'elf': True}
                                                                            for file, name, info in STUDIO]})
    groups.append({'group': "Typed at Elf/OS's prompt", 'items': [{'id': f'elfos/{i}', 'name': name, 'cmd': cmd, 'info': info, 'keys': [[], []], 'elf': True}
                                                                 for i, (cmd, name, info) in enumerate(ELFOS)]})
    groups.append({'group': 'Games from 101 BASIC Computer Games, 1973', 'items': [
        {'id': f'os8/{name}', 'name': f'{name} — {what}', 'cmd': f'EXE {name}.BA\r', 'info': f'<b>{name}:</b> {what}. {how} Ctrl-C ends it.', 'keys': [[], NUMBERS], 'os8': True} for name, what, how in OS8_GAMES]})
    # each ROM bank's own programs come first, and B8Script's last: they have ROM bank 0 to themselves, where they run at full speed
    groups.sort(key=lambda g: 'B8Script' in g['group'])      # (the rest stays in its order)
    # an image without the $FF that fills it up, for the page starts with an erased flash
    image = lambda name: base64.b64encode(open(places.rom(name + '.bin'), 'rb').read().rstrip(b'\xFF')).decode()
    roms = [dict(name=NAMES[name][0], kind=NAMES[name][1], data=image(name)) if name else dict(name='', kind='', data='') for name in banks()]
    files = [{'file': file, 'data': base64.b64encode(open(os.path.join(places.APPLE1, 'files', file), 'rb').read()).decode()} for file in sorted(os.listdir(os.path.join(places.APPLE1, 'files')))]
    # the pages at the start go first: the languages look for theirs among the first 31 files of the folder
    files += [{'file': name, 'data': base64.b64encode(data).decode()} for name, data in [*start_files(), *build_kim1.files().items(), *build_pet.files().items(), *build_chip8.files().items(), *build_elf.files().items(), *zx81_files(), *build_riscv.files(), *forth_files(), *smalltalk_files(), *sheet_files(), *term_files()]]
    stories = [{'file': file, 'name': name, 'info': info, 'data': base64.b64encode(open(os.path.join(places.ZORK, file), 'rb').read()).decode()}
               for file, name, info in STORIES]
    card = built_card(args.clone)

    page = read('simulator', 'template.html')
    for mark, text in (('PROGRAMS', json.dumps(groups, ensure_ascii=False, separators=(',', ':')).replace('<', '\\u003c')),
                       ('ROMS', json.dumps(roms)), ('CARD', json.dumps(card, separators=(',', ':'))),
                       ('STORIES', json.dumps(stories, ensure_ascii=False, separators=(',', ':')).replace('<', '\\u003c')),
                       ('FILES', json.dumps(files)), ('USRCODE', str(user_at())), ('PETSET', str(build_pet.system()[1]['SET'])), ('MACHINE', read('simulator', 'machine.js')), ('MODEM', read('simulator', 'modem.js'))):
        assert page.count(f'/*{mark}*/') == 1, mark
        page = page.replace(f'/*{mark}*/', text)
    # the MIT licence wants its text to go along with every copy, and the page holds copies
    theirs = ''.join(f'\n\n{what}\n\n{read(*where)}' for what, where in (('CP/M-65 and its programs', (places.CPM65, 'LICENSE.txt')), ('Zork I, II and III', (places.ZORK, 'LICENSE.txt')), ('Tristam Island', (places.ZORK, 'terms', 'TRISTAM.txt')), ('The Ghosts of Blackwood Manor', (places.ZORK, 'terms', 'GHOSTS.txt')), ('Vanyar', (places.ZORK, 'terms', 'VANYAR.txt')), ('The Library of Horror', (places.ZORK, 'terms', 'PUNYINFORM.txt')), ('Microchess', (places.APPLE1, 'chess', 'LICENSE')),
                                                              ("Microsoft's BASIC for the 6502", (places.APPLE1, 'basic', 'LICENSE')), ('Five games for the Apple 1', (places.APPLE1, 'games', 'c', 'LICENSE-2.0.txt')), ('Worple', (places.APPLE1, 'games', 'worple', 'LICENSE')), ('Mandelbrot 65', (places.APPLE1, 'games', 'mandelbrot65', 'LICENSE')), ('The games of the KIM-1', (places.KIM1, 'TERMS.txt')), ('BASIC Computer Games', (places.AHL, 'LICENSE.txt')), ('Seven of the Pascal programs', (places.programs('pascal'), 'TEGA.TXT')), ('Three of the Lisp programs', (places.programs('lisp'), 'NORVIG.TXT')), ('Blackjack, for Smalltalk', (places.programs('smalltalk'), 'blackjack', 'LICENSE.txt')), ('2048, for the RISC-V', (places.folder('riscv'), 'software', '2048', 'LICENSE')), ('The QR codes, for the RISC-V: qrcodegen.c', (places.folder('riscv'), 'software', 'qr', 'LICENSE.txt')), ('C4, for the RISC-V, by Robert Swierczek, changed for VMH11. Its source is in banks/computers/riscv/software/c4', (places.folder('riscv'), 'software', 'c4', 'LICENSE')), ('The games of CHIP-8', (places.CHIP8, 'TERMS.txt')), ("Paul Robson's games for the Studio II", (places.ELF, 'studio2', 'LICENSE.txt')), ('Clash, chess for the PDP-8', (places.PDP8, 'clash', 'LICENSE.txt')), ('E8, an editor for the PDP-8', (places.PDP8, 'e8', 'COPYING.md')), ("DEC's OS/8 for the PDP-8", (places.PDP8, 'LICENSE.md')), *zx81_terms()))
    assert '</script' not in theirs and page.count('</body></html>') == 1
    page = page.replace('</body></html>', f'<script type="text/plain" id="licences">{theirs}\n</script>\n</body></html>')
    with open(os.path.join(ROOT, 'simulator', 'index.html'), 'w', encoding='utf-8') as f:
        f.write(page)
    print(f'simulator/index.html: {sum(len(g["items"]) for g in groups)} programs, {len(page):,} characters. '
          f'ROM banks: {", ".join(f"{n} {NAMES[name][0]}" for n, name in enumerate(banks()) if name)}')


if __name__ == '__main__':
    main()
