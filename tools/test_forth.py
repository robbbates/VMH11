#!/usr/bin/env python3
"""Test the Forth of ROM bank 5, on the fast model (tools/model.c).

    python3 tools/test_forth.py                 everything: under a minute
    python3 tools/test_forth.py suite           only the Forth 2012 test suite
    python3 tools/test_forth.py suite core      only its core part, with what it printed
    python3 tools/test_forth.py ours            our own: mistakes, Ctrl-C, blocks, SAVE and RESTORE, long jumps ...
    python3 tools/test_forth.py programs        the programs on the card, and five of them in gforth too, if it is here
    python3 tools/test_forth.py few             every word with too few numbers: it has to say so
    python3 tools/test_forth.py times           how long MS is

The suite is John Hayes' and Gerry Jackson's: banks/languages/forth/tests/README.md. Its files go on a card, and each part is a
run of its own: power on, INCLUDE the tester, INCLUDE the part.
"""
import concurrent.futures
import os
import re
import shutil
import subprocess
import sys
import urllib.request

import harness_forth
import harness_vmh11
import places

SUITE = os.path.join(places.folder('forth'), 'tests')
BUILD = os.path.join(harness_vmh11.ROOT, 'build')


def card(name, files):
    """A card with these files on it: {name: bytes}. Gives the image's path."""
    top = os.path.join(BUILD, name)
    folder = os.path.join(top, 'FTH')                    # all of them go in Forth's folder, whatever their endings are
    os.makedirs(folder, exist_ok=True)
    for old in os.listdir(folder):
        os.unlink(os.path.join(folder, old))
    for n, data in files.items():
        with open(os.path.join(folder, n), 'wb') as f:
            f.write(data)
    image = top + '.img'
    if os.path.exists(image):
        os.unlink(image)
    subprocess.run([sys.executable, os.path.join(harness_vmh11.HERE, 'card.py'), 'make', image, top], check=True, stdout=subprocess.DEVNULL)
    return image


# ---- the suite. Four of its files say nothing about passing them on, so they are not in the repository: they are fetched once
WHERE = 'https://raw.githubusercontent.com/gerryjackson/forth2012-test-suite/4c87e5659c5b79bd7a6664daa56603df080c6f9b/src/'
FETCHED = ['prelimtest.fth', 'utilities.fth', 'required-helper1.fth', 'required-helper2.fth']


def suite_files():
    """{name: bytes} of the whole suite."""
    folder = os.path.join(BUILD, 'forth_fetched')
    os.makedirs(folder, exist_ok=True)
    for n in FETCHED:
        path = os.path.join(folder, n)
        if not os.path.exists(path):
            data = urllib.request.urlopen(WHERE + n, timeout=30).read()
            with open(path, 'wb') as f:
                f.write(data)
    all_ = {n: open(os.path.join(d, n), 'rb').read() for d in (SUITE, folder) for n in os.listdir(d) if n.endswith(('.fth', '.fr'))}
    all_['filetest.fth'] = all_['filetest.fth'].replace(b'required-helper', b'helper')      # (our names have 12 characters at the most)
    return all_


def library():
    folder = os.path.join(places.folder('forth'), 'library')
    return {n: open(os.path.join(folder, n), 'rb').read() for n in os.listdir(folder)}


# Our card's names have 12 characters, so coreexttest.fth is COREEXT.FTH there
def short(name):
    if name.isupper():
        return name
    base, ext = name.rsplit('.', 1)
    return re.sub('(?<=.)test$', '', base).replace('required-', '')[:8].upper() + '.' + ext.upper()


# each part: what has to be there before it, and what is typed while it runs
BEFORE = ['prelimtest.fth', 'tester.fr']
MORE = BEFORE + ['core.fr', 'utilities.fth', 'errorreport.fth']
TYPED = {'core.fr': b'abc def\r'}
PARTS = {'core': BEFORE + ['core.fr', 'coreplustest.fth']}
PARTS.update({n: MORE + [n + 'test.fth'] for n in ('coreext', 'block', 'double', 'exception', 'facility', 'tools', 'searchorder', 'string')})
PARTS['string'] = MORE + ['STRINGS.FTH', 'stringtest.fth']         # (three of its words are on the card)
PARTS['file'] = MORE + ['coreexttest.fth', 'filetest.fth']


def suite_part(image, part):
    keys = b''.join(b'INCLUDE %s\r' % short(n).encode() + TYPED.get(n, b'') for n in PARTS[part]) + b'DECIMAL CR .( Errors: ) #ERRORS @ . DEPTH .\r'
    out = harness_forth.run(keys, card=image).decode('latin-1').replace('\r', '')
    # no test may say that it failed, no mistake may have ended a file, and at the end 0 errors and an empty stack are counted
    good = (out.endswith('Errors: 0 0  ok\n') and not re.search(r'INCORRECT RESULT|WRONG NUMBER OF RESULTS| line \d+$', out, re.M)
            and out.count(' ok\n') == len(PARTS[part]) + 1)
    return good, out


def suite(only=()):
    image = card('forth_suite', dict(library(), **{short(n): data for n, data in suite_files().items()}))
    bad = 0
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count()) as pool:
        runs = [(p, pool.submit(suite_part, image, p)) for p in PARTS if not only or p in only]
        for part, run in runs:
            good, out = run.result()
            bad += not good
            print(f'suite, {part}: ' + ('passes' if good else 'FAILS'))
            if only or not good:
                print(out)
    return bad


# ---- our own: what is typed, what has to be printed. (name, lines, [what must come, in this order], [timed keys])
FILES = {'BAD.FTH': b'1 2 +\r\n: X 5 ;\r\nX frob 3\r\n', 'OUTER.FTH': b'5 .\r\nINCLUDE BAD.FTH\r\n6 .\r\n',
         'NEST.FTH': b'5 . INCLUDE IN.FTH 6 .\r\n7 .\r\n', 'IN.FTH': b'1 .\n2 .\n', 'BADBLK.FTH': b'3 LOAD\r\n',
         'REMARK.FTH': b'5 . \\ ' + b'frob ' * 200 + b'\r\n6 .\r\n\\ ' + b'x' * 253 + b'\r\n7 .\r\nfrob\r\n',
         'LONG.FTH': b': L 0 DO I 3 = IF ' + b'1 DROP\r\n' * 150 + b' 99 . ELSE ' + b'2 DROP\r\n' * 10 + b'I . THEN LOOP ;\r\n: W BEGIN ' + b'1 DROP\r\n' * 90
                     + b'1- DUP WHILE ' + b'1 DROP\r\n' * 60 + b'REPEAT . ;'}
OURS = [
    ('mistakes', ['1 2 frob', '.S', '1 0 /', '1 0 MOD', '1 0 0 UM/MOD', "' nono", 'CREATE', '-5 THROW', '99 THROW', 'ABORT', ': AB 1 ABORT" broken" ;', 'AB', ': Q 1 IF ;', 'Q', 'IF', 'DROP'],
     ['What is it: frob', '<0>', 'Division by zero: /', 'Division by zero: MOD', 'Division by zero: UM/MOD', 'What is it: nono', 'A name is missing', 'Return stack full', 'Error 99', 'Aborted: ABORT',
      'broken: AB', 'Unfinished IF, DO or CASE: ;', 'What is it: Q', 'Only inside a word: IF', 'Stack empty: DROP']),
    ('stacks', [': R1 RECURSE ;', 'R1', ': R2 1 RECURSE ;', 'R2', ': R3 DROP RECURSE ;', 'R3', ': R4 BEGIN DROP AGAIN ;', 'R4', '1 .'],
     ['Return stack full: R1', 'Stack full: R2', ': R3', 'Stack empty: R4', '1  ok']),
    ('files', ['INCLUDE NEST.FTH', 'INCLUDE OUTER.FTH', 'X .', 'INCLUDE NO.FTH', '200 BLOCK', 'FORGET DUP', '40000 40000 ALLOT ALLOT'],
     ['5 1 2 6 7  ok', '5 \nWhat is it: frob in BAD.FTH line 3', '5  ok', 'No such file: NO.FTH', 'No such block: BLOCK', 'In the ROM: DUP']),
    ('long remarks', ['INCLUDE REMARK.FTH'], ['5 6 7', 'What is it: frob in REMARK.FTH line 5']),
    ('blocks', ['3 BUFFER 1024 BLANK S" 1 . frob 2 ." 3 BLOCK 128 + SWAP MOVE UPDATE FLUSH', '3 LOAD', '3 LIST', 'INCLUDE BADBLK.FTH'],
     ['What is it: frob in block 3', '\n 2 1 . frob 2 .', 'What is it: frob in block 3']),
    ('numbers', ['-7 2 / . -7 2 MOD . 7 -2 / . 7 -2 MOD .', '-32768 -1 / .', '70000. D. 0. D.', "%101 . $-FF . #12 . 'A' . -1 U.", 'HEX FF DECIMAL .', "'A .", '1.2'],
     ['-4 1 -4 -1', '-32768', '70000 0', '5 -255 12 65 65535', '255', '65  ok', 'What is it: 1.2']),
    ('save', [': SQ DUP * ;', ': HELLO CR ." HELLO " 7 SQ . ;', 'VARIABLE V 1234 V !', "' HELLO AUTOSTART", 'SAVE T.IMG', None, 'V', 'RESTORE T.IMG', 'V @ .', ': NEW 5 SQ . ;', 'NEW',
              'MARKER GONE', ': LATE 1 ;', 'GONE', 'LATE', 'NEW'],
     ['What is it: V', 'HELLO 49  ok', '1234  ok', '25  ok', 'What is it: LATE', '25  ok']),
    ('see', [': T 5 0 DO I . LOOP DUP IF ." HI" THEN ;', 'SEE T', 'SEE DUP', '7 CONSTANT Q', 'SEE Q', 'SEE SPACES'],
     ['DO', 'I', 'LOOP', 'IF', 'S"HI"', 'EXIT', 'In machine code', 'CONSTANT 7', 'SPACE', 'AGAIN']),
    ('words', ['WORDS', ': MINE ;', 'WORDS', 'CODE X', '2 ENVIRONMENT? .', 'S" MAX-N" ENVIRONMENT? .', 'INCLUDE ENVIRON.FTH', 'S" MAX-N" ENVIRONMENT? . .'],
     ['DUP', '\nMINE', 'no CODE words', '0  ok', '-1 32767']),
    ('long jumps', ['INCLUDE LONG.FTH', '5 L', '4 W'],
     ['0 1 2 99 4', '0  ok']),
    ('old', ['INCLUDE FIGFORTH.FTH', '5 VARIABLE X X @ .', ': C3 ASCII A . R@ DROP ; C3', 'VOCABULARY NEWS NEWS DEFINITIONS : DUP 77 ; FORTH DEFINITIONS 1 DUP . . NEWS DUP .', '100. 7 M/MOD D. .'],
     ['5  ok', '65', '1 1 77', '14 2']),
]
STOPPED = [(': L BEGIN AGAIN ;', 'L'), (': L 1 BEGIN 1+ DUP 0= UNTIL ;', ': LL BEGIN L AGAIN ; LL'), (': L BEGIN 1 0 DO LOOP AGAIN ;', 'L'), ('KEY', '1'), ('60000 MS', '1'),
           (': L BEGIN 65 EMIT AGAIN ;', 'L')]


def in_order(out, wanted):
    at = 0
    for w in wanted:
        i = out.find(w, at)
        if i < 0:
            return w
        at = i + len(w)


def ours(only=()):
    image = card('forth_ours', dict(library(), **FILES))

    def one(case):
        name, lines, wanted = case
        cut = lines.index(None) if None in lines else len(lines)            # None: the machine is switched off and on there
        out, disk = '', image
        for part in (lines[:cut], lines[cut + 1:]):
            if part:
                saved = f'{image}.{name.replace(" ", "")}'
                out += harness_forth.run(b''.join(line.encode() + b'\r' for line in part), card=disk, card_out=saved, maxsteps=1_000_000_000).decode('latin-1').replace('\r', '')
                disk = saved
        lost = in_order(out.split('bytes free', 1)[1], wanted)
        return name, lost, out

    def stopped(case):
        """Ctrl-C, pressed when the second line has been typed and a little more: the words are still there."""
        first, second = case
        typed = f'{first}\r{second}\r'.encode()
        quiet = len(harness_forth.run(first.encode() + b'\r' + second[:-1].encode(), card=image, maxsteps=100_000_000))
        out = harness_forth.run(typed, timed=[(quiet + 2, 3), (quiet + 12, b'5 .\r')], card=image, maxsteps=1_000_000_000).decode('latin-1').replace('\r', '')
        return 'Ctrl-C: ' + first, in_order(out, ['Stopped', '5  ok']), out
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count()) as pool:
        runs = [pool.submit(one, c) for c in OURS if not only or c[0] in only] + [pool.submit(stopped, c) for c in STOPPED if not only or 'stop' in only]
        bad = 0
        for run in runs:
            name, lost, out = run.result()
            print(f'ours, {name}: ' + ('passes' if lost is None else f'FAILS: no {lost!r}'))
            bad += lost is not None
            if lost is not None or only:
                print(out)
    return bad


# Each program on the card: what is typed after INCLUDE, and what has to come.
PROGRAMS = [
    ('SIEVE.FTH', '', ['1899 primes']), ('HANOI.FTH', '3 HANOI\r', ['1-3 1-2 3-2 1-3 2-1 2-3 1-3', '7 moves']),
    ('QUEENS.FTH', '', ['Q . . . . . . .', '. . . . Q . . .', '92 ways']), ('MORSE.FTH', 'MORSE SOS VMH11\r', ['... --- ...  ...- -- .... .---- .----']),
    ('MANDEL.FTH', '', ['......                                              +.#*+===']),
    ('ROOMS.FTH', 'N\rTAKE LAMP\rW\rTAKE KEYRING\rE\rE\rOPEN CHEST\rINVENTORY\r', ['A hall.', 'LAMP', 'Taken.', 'Your lamp shows a cellar', 'Taken.', 'A hall.', 'A study', 'The third key fits', 'KEYRING', 'LAMP']),
    ('LIFE.FTH', 'xGLIDER LIVE\rx', ['1 generations', 'GLIDER LIVE', ' O ', '1 generations', ' ok']),
    ('EDIT.FTH', '1 EDIT\r: HI ." Hello from a block" ;\rHI CR\x1b1 LOAD\r', ['Block 1 ', '1 LOAD Hello from a block']),
    ('TT.FTH', 'tt\rxJJK LLL qn', ['T E T R I S', 'Score:', 'Press any key', 'Again?', ' ok']),
    ('NIBBLES.FTH', 'NIBBLES\riiilllkq', ['&', '*', '*', '*', ' ok']),
    ('WUMPUS.FTH', 'play\rm\r99\rx\r', ['HUNT THE WUMPUS', 'BE CAREFUL.', 'YOU ARE IN ROOM', '(S)HOOT OR (M)OVE?', 'WHERE TO?', 'WHERE TO?']),
    ('WARRIOR.FTH', 'E WALK\r: BRAIN BEGIN E WALK AGAIN ;\rPLAY BRAIN\rFAST 11 TEST LEFTHAND\r', ['not in the dungeon', 'Serpentine', 'Unable to walk there!', 'Fire Walk With Me', 'She made it.', 'Level 11  actions']),
    ('LIFT.FTH', '5G2U', ['LIFT SIMULATOR', '5G', '2U', '[UP]']),
]
ELSEWHERE = {'SIEVE.FTH': '', 'HANOI.FTH': '3 HANOI', 'QUEENS.FTH': '', 'MORSE.FTH': 'MORSE SOS VMH11', 'MANDEL.FTH': ''}    # these run in gforth too


def programs(only=()):
    where = places.programs('forth')
    image = card('forth_programs', dict(library(), **{f: open(os.path.join(where, f), 'rb').read() for f in os.listdir(where) if f.endswith('.FTH')}))

    def one(case):
        name, keys, wanted = case
        out, disk = '', image
        keys = f'INCLUDE {name}\r{keys}'
        # what comes after an Esc is typed at the machine switched on again: Esc and a key in the same moment would be an arrow or its like
        for part in re.findall('[^\x1b]+\x1b?', keys):
            out += harness_forth.run(part.encode(), card=disk, card_out=f'{image}.{name}', maxsteps=300_000_000).decode('latin-1').replace('\r', '')
            disk = f'{image}.{name}'
        out = out.split('bytes free\n', 1)[1]
        lost, more = in_order(out, wanted), ''
        if lost is None and name in ELSEWHERE and shutil.which('gforth'):
            theirs = subprocess.run(['gforth', os.path.join(where, name), '-e', ELSEWHERE[name], '-e', 'cr bye'], capture_output=True, text=True, timeout=60).stdout
            theirs = [line.rstrip() for line in theirs.split('\n') if line.strip()]
            mine = [line.rstrip() for line in out.split('\n')]
            mine[0] = mine[0].replace(f'INCLUDE {name} ', '', 1)
            lost = next((line for line in theirs if line not in mine), None)
            more = ', and gforth prints the same'
        return name, lost, out, more
    bad = 0
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count()) as pool:
        for name, lost, out, more in pool.map(one, [c for c in PROGRAMS if not only or c[0] in only]):
            print(f'programs, {name}: ' + ('runs' + more if lost is None else f'FAILS: no {lost!r}'))
            bad += lost is not None
            if lost is not None or only:
                print(out[-2500:])
    return bad


def times():
    """MS has to be a millisecond: 7,372.8 steps."""
    steps = []
    for n in (100, 1100):
        harness_forth.run(b'%d MS\r' % n, maxsteps=1_000_000_000)
        steps.append(harness_forth.last['steps'])
    ms = (steps[1] - steps[0]) / 1000 / 7372.8
    print(f'1 MS is {ms:.4f} milliseconds: ' + ('good' if abs(ms - 1) < 0.01 else 'FAILS'))
    return abs(ms - 1) >= 0.01


# Mistakes that take more from the stack than there is, and go on doing it: in every kind of loop, and in a word that calls itself
TAKERS = ['+', 'DROP', 'DROP DROP', '1 V +! DROP', 'V +!', '1 V ! DROP DROP', '2DROP 2DROP 1', 'C!', '1 SWAP DROP DROP', '2DROP 1 1 +', 'DROP DROP DROP 1 2 3 2DROP DROP', 'N', '1 N', '1 1 N DROP', '!',
          '0 PAD C! DROP DROP', '2! 5', '* 7 7 2DROP', 'D+ 1', 'ROT DROP DROP', '2SWAP 2DROP 1 DROP']
LOOPS = ['300 0 DO {} LOOP', '1000 0 DO {} 1 +LOOP', 'BEGIN {} AGAIN', 'BEGIN {} 0 UNTIL', 'BEGIN 1 WHILE {} REPEAT', '{} RECURSE']


def leaks():
    """Each has to end with 'Stack empty', and the word KEEP, made before, still has to be there and to work."""
    def one(case):
        loop, taker = case
        typed = f': KEEP 77 . ; VARIABLE V : N DROP DROP ; : T {loop.format(taker)} ;\r1 1 T\r.S\rKEEP\r'
        try:
            out = harness_forth.run(typed.encode(), maxsteps=60_000_000).decode('latin-1').replace('\r', '')
        except RuntimeError as e:
            return case, str(e)                     # the machine itself ran away
        return case, None if in_order(out, ['1 1 T', 'Stack empty', '<0>', 'KEEP 77']) is None else out[-300:]
    cases = [(loop, taker) for loop in LOOPS for taker in TAKERS]
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count()) as pool:
        bad = [(case, what) for case, what in pool.map(one, cases) if what]
    for case, what in bad:
        print('leaks:', case, what)
    print(f'leaks: {len(cases) - len(bad)} of {len(cases)} mistakes that empty the stack are noticed, and do no harm')
    return len(bad)


def toofew():
    """Every word that takes something, with one number too few, two too few, and so on down to none: it has to say 'Stack empty', and the word
    KEEP, made before, still has to work. What a word takes is read from its line in the source: ( n1 n2 -- n3 ). Left out are the
    words that read a name or are for the compiler, those that take as many as they are told to, and those for files, which give
    -4 as their result instead of a message. And DABS, which has nothing to do with the lower half of a number that is not negative, and
    ACCEPT, which takes a key from this test before it finds out."""
    folder, two = places.folder('forth'), re.compile(r'(u|x)?d\d?$')
    words = {}
    for name in ('forth.asm', 'kernel.fs'):
        for line in open(os.path.join(folder, name), encoding='utf-8'):
            m = re.match(r'(;:|:) ([^_\s]\S*) \( (.*?)-- ', line)
            if m and not re.search(r'"|\.\.\.|\*x|\*n|\bfid\b|\bior\b|\bdest\b|\borig|IMMEDIATE|COMPILE-ONLY', line) and m[2] not in ('LITERAL', 'COMPILE,', 'EXIT', 'DABS', 'ACCEPT'):
                n = sum(2 if two.match(cell) else 1 for cell in m[3].split())
                if n:
                    words[m[2]] = n

    def one(case):
        word, n = case
        typed = f': KEEP 77 . ; : T {word} ;\r{"1 " * n}T\r.S\rKEEP\r'
        try:
            out = harness_forth.run(typed.encode(), maxsteps=60_000_000).decode('latin-1').replace('\r', '')
        except RuntimeError as e:
            return case, str(e)
        return case, None if in_order(out, ['T', 'Stack empty', '<0>', 'KEEP 77']) is None else out[-200:]
    cases = [(word, k) for word, n in words.items() for k in range(n)]
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count()) as pool:
        bad = [(case, what) for case, what in pool.map(one, cases) if what]
    for case, what in bad:
        print('few:', case, what)
    print(f'few: {len(words)} words with too few numbers, in {len(cases)} ways: {len(cases) - len(bad)} say so, and do no harm')
    return len(bad)


def paste():
    """Programs pasted at the full speed of the line, into a UART that takes time, from a terminal that stops at once when it is told to and
    from one that sends 8 more characters. tools/paste_basic.py says how."""
    def one(case):
        (name, typed, wanted), end, extra = case
        text = open(os.path.join(places.programs('forth'), name), 'rb').read().replace(b'\r\n', b'\n').replace(b'\n', end)
        job = b''.join(len(t).to_bytes(2, 'big') + t for t in (b'', text, typed + b'\r'))
        p = subprocess.run([harness_vmh11.MODEL, 'bursts', places.rom('forth.bin'), '640', str(extra)], input=job, capture_output=True, timeout=110)
        return case, p.stderr.strip() == b'0' and wanted in p.stdout
    cases = [(program, end, extra) for program in (('MORSE.FTH', b'MORSE SOS', b'... --- ...'), ('QUEENS.FTH', b'QUEENS', b'92 ways'), ('ROOMS.FTH', b'N', b'A hall'))
             for end in (b'\r', b'\n', b'\r\n') for extra in (0, 8)]
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count()) as pool:
        bad = [case for case, good in pool.map(one, cases) if not good]
    print(f'paste: {len(cases) - len(bad)} of {len(cases)} pastes came whole', *bad)
    return len(bad)


def main():
    what = sys.argv[1:]
    bad = 0
    harness_vmh11.build()
    if not what or what[0] == 'suite':
        bad += suite(what[1:])
    if not what or what[0] == 'ours':
        bad += ours(what[1:])
    if not what or what[0] == 'programs':
        bad += programs(what[1:])
    if not what or what[0] == 'leaks':
        bad += leaks()
    if not what or what[0] == 'few':
        bad += toofew()
    if not what or what[0] == 'paste':
        bad += paste()
    if not what or what[0] == 'times':
        bad += times()
    sys.exit(bad != 0)


if __name__ == '__main__':
    main()
