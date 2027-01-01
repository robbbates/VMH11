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
import os
import re
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor

import harness_talk
import places

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
TEXTS = os.path.join(ROOT, 'banks', 'shared', 'start')
CLEAN = b'\x1bc'


class ROM:
    """What the test has to know of a ROM. plain: what it greets with when there is no text. ready: the end of that, behind which it waits.
    ask, answer: a line to type, and what must come of it. words: for each number of the page, what its program says first. folders: where its
    programs are. tries: what the page says to try, a list of (typed, what then comes). keep: such a list to put something in RAM, and back: the same after RESET, to see that it is there"""
    def __init__(self, text, plain, ask, answer, words, folders, tries=(), keep=(), back=(), quiet=0.3, again=None, head=None, needs=()):
        self.needs = needs                  # what has to be on every card, or the ROM does not start: (the card's folder, a file)
        self.text, self.plain, self.ask, self.answer, self.words, self.folders = text, plain, ask, answer, words, folders
        self.tries = tries
        self.keep, self.back, self.quiet = keep, back, quiet
        self.head = plain.partition('\r\n')[0] if head is None and '\r\n' in plain else head or ''    # what stands there when the text's first screen comes
        self.again = again or plain         # what it greets with after a RESET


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


def card_of(name, folder, text=True):
    """A card's image with the ROM's programs, and its text."""
    path = os.path.join(folder, f'{name}{"" if text else "-no-text"}.img')
    card = lambda *args: subprocess.run([sys.executable, os.path.join(ROOT, 'tools', 'card.py'), *args], check=True, stdout=subprocess.DEVNULL)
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
    vmh11 = harness_talk.Talk(name, card)
    vmh11.wait(rom.plain[-4:])
    took = vmh11.seconds
    vmh11.quiet(rom.quiet)
    same(vmh11.said, rom.plain, 'with no text')
    vmh11.type(rom.ask).wait(rom.answer)
    off(vmh11)
    return f'{took:.3f} s to the prompt'


def line(name, card, bare):
    """The line comes. Then another key than Esc."""
    rom = ROMS[name]
    first = read_text(name)[0][0]
    vmh11 = harness_talk.Talk(name, card)
    vmh11.wait(first)
    took = vmh11.seconds
    vmh11.quiet(rom.quiet)
    same(vmh11.said, rom.head + first, 'the line')
    vmh11.type(rom.ask)
    got = vmh11.wait(rom.answer) + vmh11.quiet(rom.quiet)
    same(got[:len(CLEAN + rom.plain.encode())], CLEAN + rom.plain.encode(), 'after another key')
    without = harness_talk.Talk(name, bare if rom.needs else None)
    without.wait(rom.plain[-4:])
    without.quiet(rom.quiet)
    without.type(rom.ask)
    same(got[len(CLEAN) + len(rom.plain):], without.wait(rom.answer) + without.quiet(rom.quiet), 'what was typed')
    off(vmh11)
    off(without)
    return f'{took:.3f} s to the line'


def early(name, card):
    """Keys that came before the line. A terminal sends them at once, and minds the UART's RTS."""
    rom = ROMS[name]
    vmh11 = harness_talk.Talk(name, card)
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
        vmh11 = harness_talk.Talk(name, card)
        vmh11.wait(screens[0])
        vmh11.type('\x1b')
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
    vmh11 = harness_talk.Talk(name, card)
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
    vmh11 = harness_talk.Talk(name, card)
    vmh11.wait(read_text(name)[0][0])
    for typed, comes in ROMS[name].tries:
        vmh11.type(typed).wait(comes)
        vmh11.quiet(0.05)
    off(vmh11)


def survive(name, card, look):
    """RESET, with something that has to be there afterwards."""
    rom = ROMS[name]
    screens, _ = read_text(name)
    vmh11 = harness_talk.Talk(name, card)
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


def jobs(name, folder):
    card, bare = card_of(name, folder), card_of(name, folder, text=False)
    rom = ROMS[name]
    _, numbers = read_text(name)
    if not rom.needs:
        yield 'no card', lambda: nothing(name, None)
    yield 'a card with no text', lambda: nothing(name, bare)
    yield 'the line, and another key', lambda: line(name, card, bare)
    yield 'keys that came early', lambda: early(name, card)
    yield 'the whole page', lambda: page(name, card)
    for n in numbers:
        yield f'number {n}', lambda n=n: number(name, card, n)
    yield 'what the page says to try', lambda: tries(name, card)
    if rom.keep:
        yield 'RESET', lambda: survive(name, card, False)
        yield 'RESET, and the page', lambda: survive(name, card, True)


def main(args):
    show = None
    if '--show' in args:
        at = args.index('--show')
        show = args[at + 1]
        del args[at:at + 2]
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
    print(f'{"all good" if not bad else f"{bad} WRONG"}, {time.time() - began:.0f} s')
    return bad > 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
