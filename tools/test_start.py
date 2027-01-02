#!/usr/bin/env python3
"""The page that says how a ROM bank works: banks/shared/start.asm, and its texts in banks/shared/start.

    python3 tools/test_start.py                 every ROM that has one
    python3 tools/test_start.py basic lisp      only these
    python3 tools/test_start.py basic --show 3  what one number of the page brings on the screen

For each ROM it is switched on with a real card in the slot, as a person would, and the terminal's side is played here:
    - with no card, and with a card that has no texts: the same greeting, and nothing else
    - the line with "Esc", and then another key as the first one: nothing is lost, and the screen is as it is without the text. The same with keys
      that were typed before the line was there
    - Esc: every screen of the text, to the letter, and the prompt behind it, by Esc and by Enter
    - what the page says to try, and what comes of it
    - every number of the page: what it types, and the program's first words
    - RESET, with something in RAM that has to survive: with no look at the page, and after all of it was read
B8Script's programs are in its own repository: a clone of it beside this one, or where B8SCRIPT says. Without that its numbers are left out.
And the texts themselves: 79 columns, 23 lines, and only characters that every terminal has.
"""
import glob
import os
import re
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor

import card as cardfile
import harness_talk
import places
import zx81

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
TEXTS = os.path.join(ROOT, 'banks', 'shared', 'start')
CLEAN = b'\x1bc'


class ROM:
    """What the test has to know of a ROM. plain: what it greets with when there is no text. ready: the end of that, behind which it waits.
    ask, answer: a line to type, and what must come of it. words: for each number of the page, what its program says first. folders: where its
    programs are. tries: what the page says to try, a list of (typed, what then comes). keep: such a list to put something in RAM, and back: the same after RESET, to see that it is there"""
    def __init__(self, text, plain, ask, answer, words, folders, tries=(), keep=(), back=(), quiet=0.3, again=None, head=None, needs=(), starts=None, empty=None, again_line=('', ''), early=True):
        self.early = early                  # does it keep keys that come before it asks for one?
        self.again_line = again_line        # for one that cleans the screen itself: the line once more, when it waits for its first key, and how that goes
        self.empty = empty                  # what such a one says to an empty slot
        self.starts = starts                # a computer that starts by itself under the line: how to make its card, a function of the image's path
        self.needs = needs                  # what has to be on every card, or the ROM does not start: (the card's folder, a file)
        self.text, self.plain, self.ask, self.answer, self.words, self.folders = text, plain, ask, answer, words, folders
        self.tries = tries
        self.keep, self.back, self.quiet = keep, back, quiet
        self.head = '' if starts else plain.partition('\r\n')[0] if head is None and '\r\n' in plain else head or ''    # what stands there when the text's first screen comes
        self.again = again or plain         # what it greets with after a RESET


class Chosen(harness_talk.Talk):
    """ROM bank 11, which is four computers: its menu is answered each time, and what it said up to there is left out."""
    def __init__(self, number, card):
        self.number = number
        super().__init__('6502', card)
        self.choose()

    def choose(self):
        self.wait('RESET comes back here. ')
        self.type(self.number).wait(CLEAN)
        self.said = b''

    def reset(self):
        was = self.said
        super().reset()
        self.choose()
        self.said = was + self.said


CHOSEN = {'apple1': '1', 'kim1': '2', 'pet': '3'}


def talk(name, card):
    return Chosen(CHOSEN[name], card) if name in CHOSEN else harness_talk.Talk(name, card)


B8SCRIPT = next((d for d in (os.environ.get('B8SCRIPT', ''), os.path.join(ROOT, '..', 'B8Script'), os.path.join(ROOT, '..', 'robbbates', 'b8script')) if os.path.isdir(d)), None)

ROMS = {
    'b8script': ROM('B8SCRIPT.TXT', '>', '"HELLO"$\r', '\r\nHELLO',
                    {'1': 'a d move, w rotate, s down,', '2': 'NIBBLE\r\n\r\nSpeed 1', '3': 'SUPER STAR TREK\r\n', '4': 'HUNT THE WUMPUS\r\n', '5': 'INVADERS\r\n\r\n, and . move', '6': 'MINESWEEPER\r\n',
                     '7': 'You play against the machine.', '8': '::::::;;~x~;;::::'},
                    [os.path.join(B8SCRIPT, 'games'), os.path.join(B8SCRIPT, 'programs')] if B8SCRIPT else [],
                    keep=[('1 [W 41 1+#]"KEPT"$\r', '\r\n>'), ('\x07', 'KEPT'), (' 7a!\r', '\r\n>')], back=[('a@#\r', '\r\n7'), ('W\r', '42'), ('\x07', 'KEPT')],
                    tries=[('"HELLO"$\r', '\r\nHELLO'), ('1 2 3+#\r', '\r\n>'), ('\x07', '\r\n5'), ('\x0c', '2 3+#\r\n'), ('\x07', '\r\n5'), ('FIVE\x13', '\r\n>'), ('\x0e', '\r\n>'),
                           ('\x07', '\r\n>'), ('FIVE\x0f', '\r\n>'), ('\x07', '\r\n5'), ('\x04', 'FIVE'), ('1 1(1)\r', '>'), ('\x07', '\r\n'), ('\x03', '\r\n>')]),
    'basic': ROM('BASIC.TXT', 'VMH11 BASIC\r\nOK\r\n', 'PRINT 2+3\r', '\r\n 5 \r\nOK\r\n',
                 {'1': 'SEED? ', '2': '000000011111111111111111122222233347E7AB', '3': 'SEED (ANY NUMBER)? ', '4': 'YOUR NAME? ', '5': 'TRY YOUR HAND AT GOVERNING ANCIENT SUMERIA\r', '6': 'DO YOU WANT INSTRUCTIONS (YES OR NO)? ',
                  '7': 'WHAT IS YOUR GUESS? ', '8': 'KLINGONS REMAINING'},
                 [places.programs('basic'), places.AHL],
                 tries=[('PRINT 2+3\r', '\r\n 5 \r\nOK\r\n'), ('10 PRINT "HELLO"\r20 GOTO 10\rRUN\r', 'HELLO\r\nHELLO\r\nHELLO'), ('\x03', 'BREAK'), ('LIST\r', '20 GOTO 10\r\n'),
                        ('SAVE "HI"\r', 'OK'), ('NEW\r', 'OK'), ('LIST\r', 'LIST\r\nOK'), ('LOAD "HI"\r', '20 GOTO 10\r\n'), ('FILES\r', 'HI.BAS'), ('KILL "HI"\r', 'OK')]),
    'lisp': ROM('LISP.TXT', 'VMH11 Lisp\r\n> ', '(+ 2 3)\r', '\r\n5\r\n> ',
                {'1': 'You were only going to look at the chips', '2': 'Think of an animal.\r', '3': '*\x1b[', '4': 'tell me what is on your mind', '5': ' . . . . Q .\r', '6': 'Move disc 1 from a to c\r'},
                [places.programs('lisp')],
                tries=[('(define (square n) (* n n))\r', '\r\nsquare\r\n> '), ('(square 12)\r', '\r\n144\r\n> '), ("'(tea milk sugar)\r", '\r\n(tea milk sugar)\r\n'), ("(car '(tea milk sugar))\r", '\r\ntea\r\n'),
                       ('(square\r', '\r\n1> '), ('\x03', '\r\n> '), ('(save "SQ")\r', '\r\n> '), ('(files)\r', 'SQ.LSP'), ('(load "SQ")\r', '\r\n> '), ('(square 3)\r', '\r\n9\r\n'),
                       ('(delete "SQ")\r', '\r\n> ')]),
    'forth': ROM('FORTH.TXT', 'VMH11 Forth  48672 bytes free\r\n', '2 3 + .\r', ' 5  ok\r\n',
                 {'1': 'T E T R I S', '2': '\x1b[12;40H*', '3': 'HUNT THE WUMPUS', '4': 'N S E W go somewhere.', '5': ' generations. A key ends it', '6': 'Q . . . . . . . ', '7': '.... . .-.. .-.. ---', '8': '::::::::------------------'},
                 [places.programs('forth'), os.path.join(places.folder('forth'), 'library')],
                 tries=[(': SQUARE DUP * ;\r', ' ok\r\n'), ('12 SQUARE .\r', ' 144  ok\r\n'), ('WORDS\r', 'SQUARE'), ('SAVE SQ\r', ' ok\r\n'), ('COLD\r', 'bytes free\r\n'), (' 3 SQUARE .\r', 'What is it: SQUARE'), ('RESTORE SQ\r', ' ok\r\n'),
                        ('3 SQUARE .\r', ' 9  ok\r\n'), ('DIR\r', 'SQ')],
                 keep=[(': SQUARE DUP * ;\r', ' ok\r\n'), ('VARIABLE V 77 V !\r', ' ok\r\n')], back=[('12 SQUARE .\r', ' 144  ok\r\n'), ('V @ .\r', ' 77  ok\r\n')], again='Reset\r\n',
                 head='VMH11 Forth  48672 bytes free\r\n'),
    'smalltalk': ROM('SMALLTLK.TXT', 'VMH11 Smalltalk\r\n> ', '3 + 4\r', '\r\n7\r\n> ',
                     {'1': 'Think of an animal.\r\n', '2': 'THE BEACH\r\n', '3': 'Please tell me what has been bothering you.', '4': '1 2 3 4 5 6 7\r\nYour column? ', '5': 'Row and column? ', '6': 'You have 200 chips.',
                      '7': 'GameOfLife new run\r\n\x1b[2J\x1b[01;01H\x1b[', '8': 'Number 1\r\n. . Q . . . . . \r\n', '9': '- prompt.  Ctrl-O: another window.'},
                     [places.programs('smalltalk'), os.path.join(places.programs('smalltalk'), 'blackjack')],
                     tries=[('3 factorial\r', '\r\n6\r\n> '), ('20 factorial * 2\r', '\r\n4865804016353280000\r\n> '), ('n := 5\r', '\r\n5\r\n> '),
                            ('(1 to: 50) select: [:x | x isPrime]\r', 'List (2 3 5 7 11 13 17 19 23 29 31 37 41 43 47 )\r\n'), ("Integer compile: 'double ^self * 2'\r", '\r\nInteger\r\n> '), ('21 double\r', '\r\n42\r\n> ')],
                     head='VMH11 Smalltalk\r\n', needs=[('ST', os.path.join(places.folder('smalltalk'), 'LIBRARY.IM'))]),
    'prolog': ROM('PROLOG.TXT', 'VMH11 Prolog\r\n\r\n?- ', 'X is 2 + 3.\r', 'X = 5.\r\n',
                  {'1': 'Your square?\r\n|: ', '2': 'Can it fly?\r\n|: ', '3': 'Hello. How are you today?\r\n|: ', '4': 'You are in a shed.', '5': ' . . . Q . . . .\r\n', '6': 'Who = japanese'},
                  [places.programs('prolog')],
                  tries=[('X is 2 + 3.\r', 'X = 5.\r\n'), ('[user].\r', '|: '), ('likes(ada, tea).  likes(ben, tea).  end_of_file.\r', 'true.'), ('likes(Who, tea).\r', 'Who = ada'), (';', 'Who = ben'),
                         ('save(mine).\r', 'true.'), ('files.\r', 'MINE.PL'), ('[mine].\r', 'true')],
                  head='VMH11 Prolog\r\n'),
}


def source(name):
    return open(os.path.join(TEXTS, ROMS[name].text), encoding='ascii', newline='').read().replace('\r\n', '\n')


def read_text(name):
    """The text's screens, and what each number types."""
    whole = source(name)
    page, _, rest = re.split(r'(~(?=\d))', whole, maxsplit=1)
    screens = [s.replace('\n', '\r\n') for s in page.split('~')]
    numbers = {}
    for line in ('~' + rest).strip('\n').split('\n'):
        m = re.fullmatch(r'~(\d) (.+)', line)
        assert m, f'{name}: behind the page there are only numbers, and not {line!r}'
        assert m[1] not in numbers, f'{name}: two lines for {m[1]}'
        numbers[m[1]] = re.sub(r'\^(.)', lambda c: chr(ord(c[1]) & 31), m[2].replace('|', '\r'))
    return screens, numbers


def check_text(name):
    screens, numbers = read_text(name)
    for n, line in enumerate(source(name).split('\n'), 1):
        assert len(line.partition('~')[0]) <= 79, f'{name}: line {n} is longer than 79 characters'
        assert line.isascii() and line.isprintable() or not line, f'{name}: line {n}'
    for screen in screens[1:]:
        assert screen.startswith('\r\n') and screen.count('\n') <= 23, f'{name}: a screen of {screen.count(chr(10))} lines'
    for n in numbers:
        assert any(re.search(rf'(?m)^.*\b{n}  \S', s) for s in screens[1:]), f'{name}: nothing on the page says what {n} is'
    shown = {n for s in screens[1:] for n in re.findall(r'(?:^|   )(\d)  (?=\S)', s, re.M)}
    assert shown == set(numbers), f'{name}: the page shows {sorted(shown)}, and {sorted(numbers)} type something'


def cpm_card(path):
    subprocess.run([sys.executable, os.path.join(ROOT, 'tools', 'build_cpm.py'), '--clone', B8SCRIPT, path], check=True, stdout=subprocess.DEVNULL)


# The computers
ROMS['z80'] = ROM('CPM.TXT', '\r\nCP/M 2.2 on VMH11\r\n\r\nA>', 'DIR HELLO.*\r', '\r\nA: HELLO    ASM\r\nA>',
                  {'1': 'The lighthouse of doom', '2': 'Guess five-letter words.', '3': 'Find That Mine!', '4': 'GORILLA VT100\r\r\n\x1b[2J\x1b[H\x1b[7m', '5': 'BBC BASIC (Z80) Version 5.00', '6': '\r\nD>B8SE\r\r\n\x1b[?25h',
                   '7': 'kcalc> ', '8': '8080 Forth 83 Model'}, [], starts=cpm_card, empty='Card?\r\n',
                  tries=[('DIR\r', 'HELLO    ASM'), ('DIR B:\r', 'LIGHT    COM'), ('STAT\r', 'A: R/W, Space: '), ('TYPE HELLO.ASM\r', 'END\r\n'), ('B:\r', '\r\nB>'), ('\x03', '\r\nB>')])



def flex_card(path):
    import build_flex
    import flexdisk
    card = lambda *args: subprocess.run([sys.executable, os.path.join(ROOT, 'tools', 'card.py'), *args], check=True, stdout=subprocess.DEVNULL)
    card('make', path)
    for n, disk in enumerate((build_flex.system_disk(B8SCRIPT, own=False), flexdisk.new(80, 72, 'WORK'), build_flex.free_disk())):
        with open(f'{path}.{n}.dsk', 'wb') as f:
            f.write(bytes(disk.d))
        card('add', path, f'{n}:', f.name)


NUL = '\r\n' + 4 * '\0'                   # (FLEX sends four of them after every line, for a printer's head that has to go back)
ROMS['6809'] = ROM('FLEX.TXT', NUL + 'FLEX 9.1' + NUL + NUL + 'DATE (MM,DD,YY)? ', '1,1,27\r', '+++',
                   {'1': 'SUPER STAR TREK', '2': 'MINESWEEPER', '3': 'REVERSI\r\n\r\nPut a disc', '4': 'DUNGEON\r\n\r\nFind the stairs', '5': 'KLONDIKE\r\n\r\nBuild', '6': 'B8SF CHESS\r\r\n\x1b[2J'},
                   [], starts=flex_card, empty='Card?\r\n', early=False,     # (FLEX throws away what comes while it prints, so it is the same without the text)
                   tries=[('1,1,27\r', '+++'), ('CAT\r', 'FLEX    .SYS'), ('\x1b', 'PI      .B8S'), ('\r', '+++'), ('LIST STARTUP.TXT\r', 'TTYSET WD=80'), ('DATE 12,31,27\r', '+++'),
                          ('DATE\r', 'DECEMBER 31, 1927')])


def pascal_card(path):
    card = lambda *args: subprocess.run([sys.executable, os.path.join(ROOT, 'tools', 'card.py'), *args], check=True, stdout=subprocess.DEVNULL)
    card('make', path)
    card('add', path, '4:', os.path.join(places.PSYSTEM, 'mended.vol'))
    card('add', path, '5:', os.path.join(places.PSYSTEM, 'utility.vol'))
    card('new', path, '9:', 'WORK')
    card('new', path, '10:', 'PROGS', '512')
    folder = places.programs('pascal')
    card('add', path, '10:', *(os.path.join(folder, f) for f in sorted(os.listdir(folder)) if f.endswith(('.TEXT', '.CODE'))))


COMMAND = '\x1b[H\x1b[KCommand: E(dit, R(un, F(ile, C(omp, L(ink, X(ecute, A(ssem, D(ebug,? [II.0]'
ROMS['pascal'] = ROM('PASCAL.TXT', '\x1b[H\x1b[J\r\n\x1b[9;1HWelcome  SYSTEM,  to\r\n\r\nU.C.S.D.  Pascal  System  II.0\r\n'
                     'http://miller.emu.id.au/pmiller/ucsd-psystem-os/ version 1.3.D001\r\n\r\nCurrent date is  18-May-11\r\n' + COMMAND, 'F', '[B]',
                     {'1': 'Blackjack\r\nThis is the game', '2': 'This program plays baseball', '3': 'Anka\r\n', '4': 'I am thinking of a three-digit number', '5': 'Amazing program', '6': '  1: A1 B5 C8 D6 E3 F7 G2 H4',
                      '7': 'How many turns? '}, [], starts=pascal_card, empty='Card?\r\n',
                     again_line=('\x1b7\x1b[24;1HEsc: how this works\x1b8', '\x1b7\x1b[24;1H\x1b[K\x1b8'),
                     tries=[('E', 'No workfile is present'), ('\r', 'Edit: '), ('I', 'Insert: '), ("PROGRAM HI; BEGIN WRITELN('HELLO') END.", ''), ('\x03', 'Edit: '), ('Q', 'Quit:'), ('U', '[II.0]'),
                            ('R', '\r\nHELLO\r\n'), ('', '[II.0]'), ('FS', 'Save as what file'), ('#9:HI\r', 'Filer: '), ('Q', '[II.0]'), ('X', 'Execute what file?'), ('#9:HI\r', '\r\nHELLO\r\n')])


def disk_card(unit, disk):
    def make(path):
        card = lambda *args: subprocess.run([sys.executable, os.path.join(ROOT, 'tools', 'card.py'), *args], check=True, stdout=subprocess.DEVNULL)
        card('make', path)
        card('add', path, unit, disk)
    return make


DOT = 'CTRL-C COMES BACK TO THE DOT\r\n\r\n\r\n.'
ROMS['pdp8'] = ROM('OS8.TXT', '''\0
OS/8, DEC'S SYSTEM FOR THE PDP-8, ON THE ELEVEN CHIPS OF VMH11

THE DOT ASKS FOR A COMMAND:
    DIR                 WHICH FILES THERE ARE. DIR SYS: FOR DEC'S OWN
    TYPE HELLO.BA       A FILE ON THE SCREEN
    EXE HELLO.FT        COMPILE A PROGRAM AND RUN IT. HELLO.PA TOO
    R BASIC             BASIC. ANSWER OLD, AND THEN HELLO.BA
    EXE SPACWR.BA       STAR TREK. DIR *.BA HAS 14 GAMES MORE
    EXE CLASH.BN        CHESS. TYPE BM, THEN PB, THEN E2E4
    R E8                A SCREEN EDITOR. CTRL-Z LEAVES
    HELP DIR            DEC'S HELP FOR A COMMAND
'''.replace('\n', '\r\n') + DOT, 'DIR HELLO.*\r', 'FREE BLOCKS\r\n\x0c\r\n.',
                   {'1': '.EXE SPACWR.BA\r\n\0\0', '2': 'ARE YOU CONTINUING AN OLD GAME?', '3': 'BEGIN LANDING PROCEDURE', '4': 'DO YOU WANT INSTRUCTIONS', '5': 'THIS PROGRAM WILL PLAY CHECKERS',
                    '6': 'THIS IS CORNELL U. HOCKEY', '7': 'COMPETITIVE LIFE', '8': 'CLASH - A New Chess Program'}, [],
                   starts=disk_card('OS8-0:', os.path.join(places.PDP8, 'os8.rk05.gz')), empty='No card. Put one in and press a key\r\n', early=False,     # (OS/8 keeps no keys for later)
                   tries=[('dir\r', 'FREE BLOCKS\r\n\x0c\r\n.'), ('TYPE HELLO.BA\r', '60 END\r\n\r\n.'), ('EXE HELLO.FT\r', '  5   2.23607\r\n\r\n.'), ('R BASIC\r', 'NEW OR OLD--'), ('OLD\r', 'FILE NAME--'),
                          ('HELLO.BA\r', 'READY\r\n'), ('LIST\r', '60 END\r\n\r\nREADY\r\n'), ('RUN\r', '2.23607 \r\n\0\r\nREADY\r\n'), ('SAVE\r', 'READY\r\n'), ('\x03', '\r\n.')])
# Unix is not in this repository (docs/unix.md says why, and from where to fetch it). Without tape1.bin there, or in the folder $MINIUNIX, it is left out
TAPE = os.path.join(os.environ.get('MINIUNIX', os.path.join(places.folder('pdp11'), 'ext')), 'tape1.bin')
LEFT_OUT = []
ROMS['pdp11'] = ROM('UNIX.TXT', '@', 'rkmx\r', 'login: ',
                    {'1': 'login: root\r\n# ', '2': ' sync\r\n', '3': '/usr/games/chess\r\nChess\r\n', '4': '       1  2 14 15 16\r\n', '5': '1606938044258990275541962092341162602522202993782792835301376\r\n', '6': '# bas\r\n'},
                    [], starts=disk_card('RK0:', TAPE), empty='No card. Put one in and press a key\r\n', early=False,
                    tries=[('rkmx\r', 'login: '), ('', None), ('root\r', '# '), ('ls -l /bin\r', ' who\r\n'), ('', '# '), ('cat /etc/passwd\r', 'root:'), ('', '# '), ('sync\r', '# ')])
if not os.path.exists(TAPE):
    LEFT_OUT.append('pdp11')
    del ROMS['pdp11']


def apple_card(path):
    subprocess.run([sys.executable, os.path.join(ROOT, 'tools', 'build_apple1.py'), 'card', path], check=True, stdout=subprocess.DEVNULL)


PROGRAM = ('300: A9 C1 20 EF FF 4C 1F FF\r', '0300: ')
ROMS['apple1'] = ROM('APPLE1.TXT', '\\\r\n', 'FF00.FF0F\r', 'FF08: ',
                     {'1': 'BASIC V1.1 FOR AN APPLE 1', '2': '|BP|BP|BP|BP|BP|BP|BP|BP|60', '3': 'the castle has no electricity', '4': 'INSTRUCTIONS (Y/N)?', '5': 'Abandoned Farmhouse Adventure', '6': 'Welcome to YUM!',
                      '7': '--== MANDELBROT 65 ==--'}, [], starts=apple_card, empty='\\\r\n',
                     tries=[('FF00.FF0F\r', 'FF08: '), PROGRAM, ('300R\r', 'A\r\n'), ('C100R\r', '*'), ('\r', 'YUM.A1'), ('C100R\r', '*'), ('300.3FF MINE\r', '\r\n'), ('', None), ('C100R\r', '*'), ('\r', 'MINE.A1')],
                     keep=[PROGRAM], back=[('300R\r', 'A\r\n')])


ROMS['kim1'] = ROM('KIM1.TXT', '', '', '', {}, [])
ROMS['zx81'] = ROM('ZX81.TXT', '', '', '', {}, [])


def others(made):
    """40 other texts in the folder, so that the computer's own text is in the third sector of the directory"""
    for n in range(40):
        made.write(b'NOTE%d.TXT' % n, b'a note\r\n', 'TXT')


def card_of(name, folder, text=True):
    """A card's image with the ROM's programs, and its text."""
    path = os.path.join(folder, f'{name}{"" if text else "-no-text"}.img')
    card = lambda *args: subprocess.run([sys.executable, os.path.join(ROOT, 'tools', 'card.py'), *args], check=True, stdout=subprocess.DEVNULL)
    if ROMS[name].starts:
        ROMS[name].starts(path)
        made = cardfile.Card.load(path)
        others(made)
        made.save(path)
    else:
        card('make', path)
    # a few others first, as on a card in use
    files = [os.path.join(TEXTS, f) for f in sorted(os.listdir(TEXTS)) if text or f != ROMS[name].text]
    for where in ROMS[name].folders:
        files += [os.path.join(where, f) for f in sorted(os.listdir(where)) if os.path.isfile(os.path.join(where, f)) and not f.endswith(('.md', '.txt'))]
    for where, file in ROMS[name].needs:
        card('add', path, where + '/', file)
    if files:
        card('add', path, *files)
    return path


def same(got, want, what):
    want = want.encode('latin-1') if isinstance(want, str) else want
    assert got == want, f'{what}:\n  came   {got!r}\n  wanted {want!r}'


def off(vmh11):
    wrong = vmh11.end()
    assert not wrong, '\n'.join(wrong[:5])


def nothing(name, card):
    """No text: the greeting as always."""
    rom = ROMS[name]
    vmh11 = talk(name, card)
    vmh11.wait(rom.plain[-4:])
    took = vmh11.seconds
    vmh11.quiet(rom.quiet)
    same(vmh11.said, rom.plain, 'with no text')
    vmh11.type(rom.ask).wait(rom.answer)
    off(vmh11)
    return f'{took:.3f} s to the prompt'


def empty(name):
    vmh11 = talk(name, None)
    vmh11.wait(ROMS[name].empty)
    took = vmh11.seconds
    vmh11.quiet(1)
    same(vmh11.said, ROMS[name].empty, 'with no card')
    off(vmh11)
    return f'{took:.3f} s until it says so'


def line(name, card, bare):
    """The line comes. Then another key than Esc."""
    rom = ROMS[name]
    first = read_text(name)[0][0]
    vmh11 = talk(name, card)
    vmh11.wait(first)
    took = vmh11.seconds
    if rom.starts:                          # the computer starts under the line, and nothing has to be drawn again after a key
        vmh11.wait(rom.plain[-4:], 30)
        took = vmh11.seconds
        got = CLEAN + vmh11.said[len(first):]
    vmh11.quiet(rom.quiet)
    same(vmh11.said, rom.head + first + (rom.plain if rom.starts else '') + rom.again_line[0], 'the line')
    if rom.again_line[0]:
        got = got[:len(CLEAN) + len(rom.plain)]
    vmh11.type(rom.ask)
    if rom.again_line[1]:
        same(vmh11.wait(rom.again_line[1]), rom.again_line[1], 'the line goes')
    got = (got if rom.starts else b'') + vmh11.wait(rom.answer) + vmh11.quiet(rom.quiet)
    same(got[:len(CLEAN + rom.plain.encode())], CLEAN + rom.plain.encode(), 'after another key')
    without = talk(name, bare if rom.needs or rom.starts else None)
    without.wait(rom.plain[-4:])
    without.quiet(rom.quiet)
    without.type(rom.ask)
    same(got[len(CLEAN) + len(rom.plain):], without.wait(rom.answer) + without.quiet(rom.quiet), 'what was typed')
    off(vmh11)
    off(without)
    return f'{took:.3f} s to the ' + ('prompt' if rom.starts else 'line')


def early(name, card):
    """Keys that came before the line. A terminal sends them at once, and minds the UART's RTS."""
    rom = ROMS[name]
    vmh11 = talk(name, card)
    vmh11.quiet(0.001, 0.01)                # (its UART has been set up, and it is looking for the text)
    vmh11.type(rom.ask)
    vmh11.wait(rom.answer, 30)
    got = vmh11.said + vmh11.quiet(rom.quiet)
    assert rom.plain.encode() in got and got.count(rom.answer.encode()) == 1, got
    off(vmh11)


def page(name, card):
    """Esc, and all that there is to read. Out by Enter on the last one, and by Esc on the first one."""
    rom = ROMS[name]
    screens, _ = read_text(name)
    for out in '\x1b\r':
        vmh11 = talk(name, card)
        vmh11.wait(screens[0])
        if rom.starts:
            vmh11.wait(rom.plain[-4:], 30)
            vmh11.quiet(rom.quiet)
        vmh11.type('\x1b')
        if rom.again_line[1]:
            vmh11.wait(rom.again_line[1])
        for screen in screens[1:]:
            # (the CR behind the ~ is not sent: a clean screen's cursor is at its left edge already)
            same(vmh11.wait(screen[1:]) + vmh11.quiet(rom.quiet), CLEAN + screen[1:].encode(), 'a screen')
            vmh11.type(out)
            if out == '\x1b':
                break
        same(vmh11.wait(rom.plain[-4:]) + vmh11.quiet(rom.quiet), CLEAN + rom.plain.encode(), 'behind the page')
        vmh11.type(rom.ask).wait(rom.answer)
        vmh11.type('\x1b\x1b')              # Esc and the numbers are the program's from here on
        assert CLEAN + b'\n' not in vmh11.quiet(rom.quiet)
        off(vmh11)


def press(name, card, number):
    """A number of the page. Gives the machine, and what came."""
    rom = ROMS[name]
    screens, _ = read_text(name)
    vmh11 = talk(name, card)
    vmh11.wait(screens[0])
    vmh11.type('\x1b').wait(screens[-1][-20:] if len(screens) == 2 else screens[1][-20:])
    vmh11.type(number)
    return vmh11


def number(name, card, n):
    rom = ROMS[name]
    vmh11 = press(name, card, n)
    got = vmh11.wait(rom.words[n], 60)
    same(got[:len(CLEAN) + len(rom.plain)], CLEAN + rom.plain.encode(), 'behind the page')
    off(vmh11)


def tries(name, card):
    """What the page says to type, and what it says comes back."""
    vmh11 = talk(name, card)
    vmh11.wait(read_text(name)[0][0])
    if ROMS[name].starts:
        vmh11.wait(ROMS[name].plain[-4:], 30)
    for typed, comes in ROMS[name].tries:
        if comes is None:
            vmh11.quiet(1, 2)               # (Unix drops what comes right behind its "login:")
            continue
        vmh11.type(typed).wait(comes, 60)
        vmh11.quiet(0.05)
    off(vmh11)


def survive(name, card, look):
    """RESET, with something that has to be there afterwards."""
    rom = ROMS[name]
    screens, _ = read_text(name)
    vmh11 = talk(name, card)
    vmh11.wait(screens[0])
    for typed, comes in rom.keep:
        vmh11.type(typed).wait(comes)
    vmh11.quiet(rom.quiet)
    vmh11.reset()
    vmh11.wait(screens[0])
    if look:
        vmh11.type('\x1b')
        for screen in screens[1:]:
            vmh11.wait(screen[1:])
            vmh11.type(' ')
        vmh11.wait(rom.again[-4:])
    for typed, comes in rom.back:
        vmh11.type(typed).wait(comes)
    off(vmh11)


# ---------------------------------------------------------------- the two with a screen of their own: what counts is what stands there
def pictured(said):
    """What a terminal shows after all this: as much of a VT100 as the KIM-1 needs."""
    text, lines, row, column, kept, i = said.decode('latin-1'), {}, 1, 1, (1, 1), 0
    while i < len(text):
        m = re.compile(r'\x1b(?:\[(\??)([0-9;]*)([A-Za-z])|([78c]))').match(text, i)
        if m:
            i = m.end()
            numbers = [int(n) for n in (m[2] or '').split(';') if n]
            if m[3] == 'H': row, column = (numbers + [1, 1])[:2] if numbers else (1, 1)
            elif m[3] == 'J': lines = {}
            elif m[3] == 'K': lines[row] = lines.get(row, '')[:column - 1]
            elif m[4] == '7': kept = row, column
            elif m[4] == '8': row, column = kept
            elif m[4] == 'c': lines, row, column = {}, 1, 1
            continue
        if text[i] == '\r': column = 1
        elif text[i] == '\n': row = min(row + 1, 24)
        elif text[i] >= ' ':
            old = lines.get(row, '').ljust(column)
            lines[row], column = old[:column - 1] + text[i] + old[column:], column + 1
        i += 1
    return '\n'.join(lines.get(n, '').rstrip() for n in range(1, 25)) + '\n'


DIGITS = {' _ | ||_|': '0', '     |  |': '1', ' _  _||_ ': '2', ' _  _| _|': '3', '   |_|  |': '4', ' _ |_  _|': '5', ' _ |_ |_|': '6', ' _   |  |': '7', ' _ |_||_|': '8', ' _ |_| _|': '9', ' _ |_||_ ': 'P',
          ' _ |_||  ': 'P', '   |_ |_|': 'b', ' _ |  |_ ': 'C', '    _||_|': 'd', ' _ |_ |_ ': 'E', ' _ |_ |  ': 'F', ' _ |_|| |': 'A', '         ': ' '}


def digits(screen):
    lines = [line.ljust(40) for line in screen.split('\n')[1:4]]
    return ''.join(DIGITS.get(''.join(line[at - 1:at + 2] for line in lines), '?') for at in (3, 7, 11, 15, 21, 25))


LINE = 'Esc: how this works'
HOLLOW = '\x1b[?25l'                     # (the KIM-1's monitor puts the cursor out, and then draws)


def kim1_jobs(folder):
    screens, numbers = read_text('kim1')
    card, bare = os.path.join(folder, 'kim1.img'), os.path.join(folder, 'kim1-bare.img')
    subprocess.run([sys.executable, os.path.join(ROOT, 'tools', 'build_kim1.py'), 'card', bare], check=True, stdout=subprocess.DEVNULL)
    made = cardfile.Card.load(bare)
    others(made)
    made.write(b'KIM1.TXT', source('kim1').replace('\n', '\r\n').encode(), 'TXT')
    made.save(card)

    def start(img):
        vmh11 = talk('kim1', img)
        vmh11.wait(HOLLOW)
        took = vmh11.seconds
        vmh11.quiet(0.3, 1)
        return vmh11, took

    def keys(vmh11, text):
        """As a person presses them. The same key twice without a pause is a key that is held down, to a KIM-1."""
        for key in text:
            vmh11.type(key)
            vmh11.quiet(0.25, 0.25)

    def page_of(vmh11):
        vmh11.type('\x1b').wait(screens[1][-20:])
        vmh11.quiet(0.1)
        same(vmh11.said[vmh11.said.rindex(CLEAN):], CLEAN + screens[1][1:].encode(), 'the page')

    def plain(img):
        """No line, and the first key is a key like the others, also Esc: that is none of the KIM-1's."""
        vmh11, took = start(img)
        assert LINE.encode() not in vmh11.said and b'Tab  teletype' in vmh11.said, vmh11.said
        keys(vmh11, '\x1bN0200')
        assert digits(pictured(vmh11.said))[:4] == '0200' and vmh11.said.count(CLEAN) <= 1, pictured(vmh11.said)
        off(vmh11)
        return f'{took:.3f} s to the digits'

    def other():
        vmh11, took = start(card)
        screen = pictured(vmh11.said)
        assert screen.split('\n')[23] == LINE and 'Tab  teletype' in screen, screen
        keys(vmh11, 'N0200')
        screen = pictured(vmh11.said)
        assert LINE not in screen and 'Tab  teletype' in screen and digits(screen)[:4] == '0200', screen
        vmh11.type('\x1b')
        vmh11.quiet(0.3, 1)
        assert vmh11.said.count(screens[1][-20:].encode()) == 0
        off(vmh11)
        return f'{took:.3f} s to the digits'

    def whole():
        vmh11, _ = start(card)
        page_of(vmh11)
        vmh11.type('\x1b').wait(HOLLOW)
        keys(vmh11, 'N0200')
        screen = pictured(vmh11.said)
        assert LINE not in screen and digits(screen)[:4] == '0200', screen
        off(vmh11)

    def pressed(n):
        vmh11, _ = start(card)
        page_of(vmh11)
        vmh11.type(n)
        seen = ''
        for _ in range(80):                     # (what stands on the digits, every tenth of a second)
            vmh11.quiet(0.1, 0.1)
            seen += digits(pictured(vmh11.said)) + '/'
        start_at = re.search(r'N(\w{4})G$', numbers[n])[1]
        if n == '9':
            assert b'MEMORY SIZE?' in vmh11.said, vmh11.said[-300:]
        else:
            assert '0000' in seen and start_at in seen, seen
            last = seen.split('/')[-6:-1]
            assert any(d[:4] != start_at for d in last) or '?' in ''.join(last), seen
        off(vmh11)

    def tried():
        """The program that the page has you press in, and a tape: saved, and there."""
        vmh11, _ = start(card)

        def says(typed, want, wait=0.3):
            keys(vmh11, typed)
            vmh11.quiet(wait, wait)
            got = digits(pictured(vmh11.said))
            assert re.fullmatch(want, got), f'{typed}: {got}, and not {want}'
        says('N0200VE6+F9+20+1F+1F+4C+00+02', '020702')
        says('N0200G', '......')
        says('S', '(02|1F)....')
        says('N0200V', '0200E6')
        says('N17F5V00+02+08+02+20', '17F920')
        says('N1800G', '0000..', 3)
        says('N0200V00', '020000')
        says('N17F9V20N1873G', '0000..', 3)
        says('N0200', '0200E6')
        vmh11.reset()                           # and what is in memory stays, with the page looked at
        vmh11.wait(HOLLOW)
        page_of(vmh11)
        vmh11.type('\r').wait(HOLLOW)
        says('N0201', '0201F9')
        off(vmh11)

    yield 'no card', lambda: plain(None)
    yield 'a card with no text', lambda: plain(bare)
    yield 'the line, and another key', other
    yield 'the whole page', whole
    for n in numbers:
        yield f'number {n}', lambda n=n: pressed(n)
    yield 'what the page says to try, and RESET', tried


def zx81_jobs(folder):
    screens, numbers = read_text('zx81')
    text = source('zx81').replace('\n', '\r\n').encode()
    programs = {os.path.basename(f): open(f, 'rb').read() for f in glob.glob(os.path.join(zx81.SOFTWARE, 'programs', '*.P'))}
    words = {'1': 'MAZEZAM', '2': 'FACTORY', '3': '0', '4': 'ZX81 PIRATE INVADERS', '5': 'ZX81 JUMP', '6': 'I THINK OF A NUMBER', '7': '', '8': 'NEURAL'}
    page = '\n'.join(line.rstrip() for line in screens[1].strip('\r\n').replace('\r', '').split('\n'))

    def started(**what):
        """Until the K is there. How long that took, in seconds."""
        m = zx81.Machine(programs, **what)
        for n in range(60):
            m.seconds(0.1)
            if zx81.text_of(m.screen()).strip() == 'K' and m.right(): return m, n / 10
        raise zx81.Wrong('no K: ' + m.terminal.text())

    def has_line(m): return [line[66:] for line in m.terminal.text().split('\n')[4:6]] == ['Esc: how', 'this works']

    def shows(m): return '\n'.join(line.rstrip() for line in m.terminal.text().strip('\n').split('\n'))

    def page_of(m):
        m.type('\x1b')
        m.seconds(1)
        same(shows(m).encode(), page, 'the page')

    def bare():
        m, took = started()
        assert 'works' not in m.terminal.text(), m.terminal.text()
        m.type('\x1bp2+2\r')
        m.wait('0/0')
        return f'{took:.1f} s to the K'

    def other():
        m = zx81.Machine(programs, text=text)
        m.seconds(0.4)
        assert LINE in m.terminal.text(), m.terminal.text()
        m, took = started(text=text)
        assert has_line(m), m.terminal.text()
        m.type('p2+2\r')
        m.wait('0/0')
        m.seconds(1)
        assert 'works' not in m.terminal.text() and m.right(), m.terminal.text()
        m.type('\x1b')
        m.seconds(1)
        assert m.right(), m.terminal.text()
        return f'{took:.1f} s to the K'

    def arrow():
        """An arrow begins with an Escape too."""
        m, _ = started(text=text)
        m.type('\x1b[A')
        m.seconds(1)
        assert 'works' not in m.terminal.text() and m.right(), m.terminal.text()

    def early():
        """A line typed while the ZX81 looks at its memory. And an Esc then."""
        m = zx81.Machine(programs, text=text)
        m.seconds(0.6)
        m.type('p2+2\r')
        m.wait('0/0')
        m = zx81.Machine(programs, text=text)
        m.seconds(0.6)
        m.type('\x1b')
        m.seconds(5)
        same(shows(m).encode(), page, 'the page')

    def whole():
        m, _ = started(text=text)
        page_of(m)
        m.type('\x1b')
        m.seconds(5)
        assert 'works' not in m.terminal.text() and m.right() and zx81.text_of(m.screen()).strip() == 'K', m.terminal.text()
        m.type('p2+2\r')
        m.wait('0/0')

    def pressed(n):
        m, _ = started(text=text)
        page_of(m)
        m.type(n)
        seen = ''
        for _ in range(90):
            m.seconds(0.1)
            seen = zx81.text_of(m.screen())
            if words[n] and words[n] in seen.replace('  ', ' ') and n != '3' or n in '37' and sum(seen.count(c) for c in '▀▄▌█▝▘▖▗▞▛▜▙▟▚') > 8: return
        raise zx81.Wrong(seen)

    def tried():
        m, _ = started(text=text)
        m.type('p2+2\r')
        m.wait('0/0')
        assert zx81.text_of(m.screen()).startswith('4'), m.terminal.text()
        m.type('10p"hello "\r')
        m.wait('10 PRINT "HELLO "')
        m.type('20g10\r')
        m.wait('20 GOTO 10')
        m.type('r\r')
        m.wait('5/10')
        m.seconds(0.5)
        m.type('k\r')
        m.wait('20 GOTO 10')
        m.type('s"mine"\r')
        m.seconds(4)
        m.type('j""\r')
        m.seconds(2)                            # (the list is on the terminal only, and not on the ZX81's screen)
        assert 'MINE' in m.terminal.text(), m.terminal.text()

    yield 'a card with no text', bare
    yield 'the line, and another key', other
    yield 'an arrow as the first key', arrow
    yield 'keys that came early', early
    yield 'the whole page', whole
    for n in numbers:
        yield f'number {n}', lambda n=n: pressed(n)
    yield 'what the page says to try', tried


def jobs(name, folder):
    if name in SCREENS:
        yield from SCREENS[name](folder)
        return
    card, bare = card_of(name, folder), card_of(name, folder, text=False)
    rom = ROMS[name]
    _, numbers = read_text(name)
    if rom.empty:
        yield 'no card', lambda: empty(name)
    elif not rom.needs:
        yield 'no card', lambda: nothing(name, None)
    yield 'a card with no text', lambda: nothing(name, bare)
    yield 'the line, and another key', lambda: line(name, card, bare)
    if rom.early:
        yield 'keys that came early', lambda: early(name, card)
    yield 'the whole page', lambda: page(name, card)
    for n in numbers:
        yield f'number {n}', lambda n=n: number(name, card, n)
    yield 'what the page says to try', lambda: tries(name, card)
    if rom.keep:
        yield 'RESET', lambda: survive(name, card, False)
        yield 'RESET, and the page', lambda: survive(name, card, True)


def alone(make, name):
    """The ZX81's model is a library, and there is only one machine in it. So each of its tests is a process of its own."""
    def run(what):
        done = subprocess.run([sys.executable, os.path.abspath(__file__), name, '--only', what], capture_output=True, text=True)
        assert done.returncode == 0, done.stdout[-1500:] + done.stderr[-1500:]
        return done.stdout.strip()
    zx81.setup()
    for what, _ in make(None):
        yield what, lambda what=what: run(what)


SCREENS = {'kim1': kim1_jobs, 'zx81': lambda folder: alone(zx81_jobs, 'zx81')}


def main(args):
    show = None
    if '--show' in args:
        at = args.index('--show')
        show = args[at + 1]
        del args[at:at + 2]
    if '--only' in args:
        print(dict(zx81_jobs(None))[args[args.index('--only') + 1]]() or '')
        return 0
    names = args or list(ROMS)
    began, bad = time.time(), 0
    with tempfile.TemporaryDirectory() as folder, ThreadPoolExecutor(os.cpu_count()) as pool:
        if show:
            vmh11 = press(names[0], card_of(names[0], folder), show)
            print(vmh11.quiet(3).decode('latin-1').replace('\x1bc', '\n-------- a clean screen\n')[:3000])
            print(vmh11.end())
            return 0
        for name in names:
            check_text(name)
            runs = [(what, pool.submit(job)) for what, job in jobs(name, folder)]
            for what, run in runs:
                try:
                    said = run.result()
                    print(f'{name}: {what}: good' + (f'. {said}' if said else ''))
                except Exception as e:
                    bad += 1
                    print(f'{name}: {what}: WRONG. {type(e).__name__}: {str(e)[:900]}')
    for name in LEFT_OUT:
        print(f'{name}: LEFT OUT, for its disk is not here')
    print(f'{"all good" if not bad else f"{bad} WRONG"}, {time.time() - began:.0f} s')
    return bad > 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
