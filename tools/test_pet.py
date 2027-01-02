#!/usr/bin/env python3
"""The PET in ROM bank 11, on the machine's model: pet.asm, and system.asm, kernal.asm and the programs from the card.

    python3 tools/test_pet.py                   everything: half a minute
    python3 tools/test_pet.py screen files      only these
    python3 tools/test_pet.py --speed           how long six programs take, and how true the PET's clock is with each

tools/pet.py is the terminal: it understands what the ROM sends, so a test can hold the 1,000 signs there against the screen's memory."""
import os
import re
import sys
import time
from concurrent.futures import ThreadPoolExecutor

import build_pet
import card as cardfile
import pet
from pet import CLOCK, Pet

B = os.path.join(pet.HERE, '..', 'build')
CLR, UP, DOWN, RIGHT, LEFT, INST, DEL = '\x1b[F', '\x1b[A', '\x1b[B', '\x1b[C', '\x1b[D', '\x1b[2~', '\x7f'


class Wrong(Exception):
    pass


def check(ok, what):
    if not ok: raise Wrong(what)


def same(p, *lines, first=0):
    """Are these the lines of the PET's screen, and does the terminal show them?"""
    p.run(0.5)                  # (a line whose number is by chance the same as before is looked at closely once in 25 interrupts)
    got = p.screen()[first:first + len(lines)]
    check(got == list(lines), 'the screen is\n' + '\n'.join(got) + '\nand should be\n' + '\n'.join(lines))
    check(not p.agrees(), p.agrees())


def done(p):
    wrong = p.talk.end()
    if '/build/pet-' in p.path: os.remove(p.path)
    check(not wrong, wrong)


def on(**more):
    """A PET of its own, with a card of its own."""
    on.n += 1
    path = os.path.join(B, f'pet-{os.getpid()}-{on.n}.img')
    files = more.pop('files', None)
    build_pet.new_card(files).save(path)
    return Pet(card=path, **more)


on.n = 0


def start():
    for rows in 24, 25, 40:
        p = on(rows=rows)
        same(p, '*** MICROSOFT BASIC OF 1978 ***', '', ' 31743 BYTES FREE', '', 'READY.', '')
        check(p.peek(0xFE66)[0] == min(rows, 25), 'the terminal has more lines than the ROM thinks')
        p.type('\r'.join(f'{n} rem {n}' for n in range(1, 31)) + '\r')
        p.ready()
        same(p, '30 REM 30', '', first=23)          # the last of the 25 lines, where only 24 can be seen
        done(p)
    p = on(answers=False)                           # a terminal that does not say how many lines it has
    same(p, '*** MICROSOFT BASIC OF 1978 ***')
    done(p)
    want = None                                     # and whatever is in the memory when the power comes, its screen is the same
    for seed in range(1, 7):
        p = on(seed=seed)
        p.type('print 2+2\r')
        p.ready()
        check(not p.agrees(), p.agrees())
        check(want in (None, p.screen()), f'with other junk in the memory ({seed}) the screen is\n' + '\n'.join(p.screen()))
        want = p.screen()
        done(p)


def editor():
    p = on()
    p.type(CLR + '10 prnt "hello"\r20 goto 20\r')
    p.ready()
    p.type(UP * 2 + RIGHT * 5 + INST + 'i\r')       # the line is changed on the screen: 10 PRINT "HELLO"
    p.ready()
    p.type('20\rlist\r')
    p.ready()
    check(' 10 PRINT "HELLO"' in p.screen(), 'INST: ' + '\n'.join(p.screen()))
    p.type(CLR + 'print 12345' + DEL * 2 + '9\r')
    p.ready()
    same(p, 'PRINT 1239', ' 1239', '', 'READY.')
    p.type(CLR + 'print"' + CLR + DOWN + '\x12x"\r')     # between quotes the keys that move the cursor are signs in reverse
    p.run(0.3)
    p.ready()
    check(p.screen()[1][:1] == 'X' and p.peek(0x8028)[0] == 0x98, 'a control character in quotes: ' + '\n'.join(p.screen()[:6]))
    long = '30 print "' + 'abcdefghij' * 6 + '"'
    p.type(CLR + long + '\r40 rem\r')
    p.ready()
    same(p, long[:40].upper(), long[40:].upper(), '40 REM')
    p.type(CLR + 'rem next row\r' + UP + long + '\r')   # a line that grows into a second row pushes the others down
    p.ready()
    done(p)


def paste():
    lines = [f'{n} print"line,{n}":a{n % 7}=a{n % 5}+{n}*2:rem {"xyz," * (n % 9)}' for n in range(100, 460, 15)]
    p = on()
    p.type('\r'.join(lines) + '\r')
    p.ready(60)
    want = build_pet.prg('\n'.join(line.upper() for line in lines))[2:-2]
    got = p.peek(0x401, len(want))
    got, want = [[re.sub(rb' +\0', b'\0', x) for x in re.split(rb'(?=\x99)', m)] for m in (got, want)]
    # (the spaces at a line's end do not get in, so the links differ: it is the lines that count)
    lines_of = lambda parts: [x[:x.index(b'\0')] for x in parts[1:]]
    check(lines_of(got)[0] == lines_of(want)[0], 'the first line')
    p.type(CLR + 'for i=1 to 3:print i:next\rlist 445\r')
    p.ready()
    check(any(x.startswith(' 445 PRINT"LINE,445":A4=A0+445*2:REM XYZ') for x in p.screen()), 'the last line of 24: ' + '\n'.join(p.screen()))
    at, n = 0x401, 0
    while True:
        on_ = int.from_bytes(p.peek(at, 2), 'little')
        if not on_: break
        number, text = int.from_bytes(p.peek(at + 2, 2), 'little'), p.peek(at + 4, on_ - at - 5)
        source = build_pet.prg(lines[n].upper().rstrip())[6:-3]
        check(number == 100 + 15 * n and text.rstrip() == source.rstrip(), f'line {100 + 15 * n}: {text} {source}')
        at, n = on_, n + 1
    check(n == 24, f'{n} lines of 24')
    done(p)


def files():
    out = os.path.join(B, f'pet-{os.getpid()}-out.img')
    p = on(card_out=out)
    def say(typed, *words, seconds=10):
        p.type(CLR + typed + '\r')
        p.run(0.1)
        p.ready(seconds)
        text = '\n'.join(p.screen())
        for w in words: check(w in text, f'{typed}: no {w!r} in\n{text}')
    say('10 print "kept":for i=1 to 3:print i;:next')
    say('save"demo",8', 'SAVING', 'READY.')
    say('save"demo",8', '?FILE EXISTS ERROR')
    say('verify"demo",8', 'VERIFYING\nOK')
    say('20 rem')
    say('verify"demo",8', '?VERIFY ERROR')
    say('save"@0:demo",8', 'SAVING')
    say('new')
    say('load"demo",8', 'SEARCHING FOR DEMO\nLOADING\nREADY.')
    say('run', 'KEPT\n 1  2  3')
    say('load"nix",8', '?FILE NOT FOUND ERROR')
    say('load"nix",4', '?DEVICE NOT PRESENT ERROR')
    say('load', '?FILE NAME ERROR')
    say('load"$",8')
    say('list', '"DEMO"', '"LIFE"', 'FILES FREE.')
    say('new')
    say('10 open1,8,2,"data,s,w":for i=1 to 200:print#1,i;",";"x"+str$(i*i):next:close1')
    say('20 open1,8,2,"data,s,r":s=0')
    say('30 input#1,a,b$:s=s+a:if st=0 then 30')
    say('40 print s;b$:close1')
    say('run', ' 20100 X 40000', seconds=30)
    say('load"demo",8')
    say('5 rem first')
    say('save"d2",8')
    say('new')
    say('10 a=7:load"chain",8')
    say('open15,8,15,"s0:d2":close15')
    say('load"d2",8', '?FILE NOT FOUND ERROR')
    say('print#3,1', '?FILE NOT OPEN ERROR')
    say('open1,8,2,"nix,s,r":open1,8,3', '?FILE OPEN ERROR')
    done(p)
    card = cardfile.Card.load(out)
    os.remove(out)
    check(card.read(b'DATA.SEQ', 'PET').split(b'\r')[199].split(b',')[1].strip() == b'X 40000', 'the data file on the card')
    text = card.read(b'DEMO.PRG', 'PET')
    check(text == build_pet.prg('10 PRINT "KEPT":FOR I=1 TO 3:PRINT I;:NEXT\n20 REM'), f'the program on the card: {text}')


def keys():
    p = on()
    p.type(CLR + '10 get k$:if k$="" then 10\r20 print asc(k$);:goto 10\rrun\r')
    p.run(1)
    for typed, code in [('a', 65), ('5', 53), ('A', 193), ('+', 43), ('\r', 13), (UP, 145), (CLR, 147), ('\t', None), (LEFT, 157), (INST, 148), (DEL, 20), ('~', 255)]:
        if code is None: continue
        p.type(typed)
        p.run(0.4)
        text = ' '.join(p.screen()).replace('  ', ' ')
        check(str(222 if code == 255 else code) in text or str(code) in text, f'{typed!r} is not {code}: {text[-60:]}')
    p.type('\x03')
    p.ready()
    check('BREAK IN  10' in '\n'.join(p.screen()) or 'BREAK IN' in '\n'.join(p.screen()), 'STOP')
    p.type(CLR + 'new\r10 if peek(151)=255 then 10\r20 print peek(151);:goto 10\rrun\r')
    p.run(2)                                        # (for a second a PET may be waiting for a line: system.asm)
    p.type('q')
    p.run(0.5)
    check(' 81  81' in ''.join(p.screen()), 'PEEK(151) while Q is down: ' + '\n'.join(p.screen()))
    a = p.screen()
    p.run(0.5)
    check(a == p.screen(), 'Q is still down')
    # and as a game looks at the board itself, with the PET's own look turned off: Q is the first key of row 2
    p.type('\x03')
    p.ready()
    p.type(CLR + 'new\r10 poke59411,60:poke59408,2\r20 a=peek(59410):if a=255 then 20\r30 poke59411,61:print a\rrun\r')
    p.run(2)
    p.type('q')
    p.run(0.3)
    check(any(x == ' 254' for x in p.screen()), 'PEEK(59410): ' + '\n'.join(p.screen()))
    done(p)


def signs():
    p = on()
    p.type('load"signs",8\r')
    p.ready()
    p.type('run\r')
    p.until(lambda: p.peek(0x807C + 7 * 80 + 31)[0] == 255, 20)
    p.run(1)
    for group in 0, 1:
        for n, name in enumerate(('a Picoterm', 'UTF-8', 'an IBM PC', 'plain')):
            p.run(1)
            check(p.peek(0x807C, 32) == bytes(range(32)) and p.peek(0x807C + 7 * 80, 32) == bytes(range(224, 256)), 'the 256 codes are not there')
            check(not p.agrees(), f'{name}, {group}: {p.agrees()}')
            check(p.terminal.utf8 == (n == 1), f'{name}: is this UTF-8?')
            shown = {p.terminal.at.get((3 + 2 * (c // 32) - p.peek(0xFE65)[0], 4 + c % 32), (b' ', False))[0] for c in range(128)}
            if n == 1:
                for s in shown: s.decode()                                                           # (all of it is good UTF-8)
                check(len(shown) >= 125, f'only {len(shown)} different signs in UTF-8')
            if n == 3: check(all(32 <= s[0] < 127 for s in shown), f'plain is not plain: {shown}')
            p.type('\t')
        p.type('2')
    done(p)


def programs():
    p = on()
    def load(name):
        p.type(CLR + f'load"{name}",8\r')
        p.ready()
        p.type('run\r')
    load('life')
    p.run(2)
    def cells(): return p.peek(0x8000, 1000)
    a = cells()
    check(set(a) <= {32, 81}, f'LIFE: {set(a)}')
    p.run(3)
    check(a != cells(), 'LIFE does not live')
    p.type('\x03')
    p.ready()
    load('catch')
    p.run(5)
    for _ in range(6): p.type('4'); p.run(.3)
    check('CAUGHT' in p.screen()[0] and p.screen()[24].startswith(tuple(' ' * n + '[' for n in range(18))), 'CATCH: the basket has not moved:\n' + '\n'.join(p.screen()))
    p.type('\x03')
    p.ready()
    load('maze')
    p.until(lambda: p.peek(0xD8)[0] == 24, 20)
    check(set(p.peek(0x8100, 400)) <= {0x4D, 0x4E}, 'MAZE')
    p.type('\x03')
    p.ready()
    load('clock')
    p.run(1)
    p.type('235959\r')
    p.run(3.5)
    check(re.match(r' 00:00:0[12]', p.screen()[0]), f'CLOCK at midnight: {p.screen()[0]}')
    check(p.peek(0x8001)[0] == 0xB0, 'CLOCK is in reverse')
    done(p)


HANDS = ('8 21 0 1 2', -1), ('9 22 0 1 2', 0), ('9 22 0 13 2', 1), ('3 16 29 1 2', 2), ('3 17 5 6 7', 3), ('12 13 1 2 3', 3), ('12 24 10 9 8', 3), ('11 12 13 1 2', -1), (
    '0 2 4 6 8', 4), ('0 13 26 1 14', 5), ('0 13 26 39 14', 6), ('3 4 5 6 7', 7), ('12 0 1 2 3', 7), ('8 9 10 11 12', 8)


def games():
    """POKER: what is a hand worth? And petfall, which is C: it starts, the pit comes up, and after the crash it prints the score and is back in BASIC."""
    p = on()
    p.type('load"poker",8\r')
    p.ready()
    p.type('run\r')
    p.until(lambda: any('KEEP WHICH' in x for x in p.screen()), 15)
    p.type('1')
    p.run(0.5)
    first = [p.peek(0x8000 + 40 * r, 7) for r in range(3, 12)]
    p.type('\r')
    p.until(lambda: any('RETURN FOR MORE' in x for x in p.screen()), 15)
    check(first == [p.peek(0x8000 + 40 * r, 7) for r in range(3, 12)], 'the card that was kept is another one')
    p.type('\x03')
    p.ready()
    for cards, worth in HANDS:
        p.type(CLR + ''.join(f'c({i})={x}:' for i, x in enumerate(cards.split())) + 'gosub700:print w\r')
        p.ready()
        check(str(worth) in [x.strip() for x in p.screen()], f'the hand {cards} is not {worth}: ' + '\n'.join(p.screen()[:5]))
    p.type(CLR + 'load"petfall",8\r')
    p.ready()
    p.type('run\r')
    p.until(lambda: any('PRESS ANY KEY' in x for x in p.screen()), 5)
    p.type(' ')
    p.until(lambda: p.screen()[0][6:11] > '00010', 15)
    check(0x66 in p.peek(0x8028, 960) or 0xA0 in p.peek(0x8028, 960), 'the pit')
    p.until(lambda: any(re.match(r'SCORE \d{5}$', x.strip().upper()) for x in p.screen()) and any('READY.' in x.upper() for x in p.screen()), 60)
    check(not any('ERROR' in x.upper() for x in p.screen()), 'the end of petfall: ' + '\n'.join(p.screen()))
    done(p)


def reset():
    p = on()
    p.type('10 rem kept\r')
    p.ready()
    p.reset()
    p.start()
    p.type(CLR + 'list\r')
    p.ready()
    check(' 10 REM KEPT' in p.screen(), 'after RESET: ' + '\n'.join(p.screen()))
    p.type('run\r')
    p.ready()
    p.type(CLR + 'new\r10 goto 10\rrun\r')          # and one that is caught in a loop
    p.run(0.5)
    p.reset()
    p.start()
    p.type('list\r')
    p.ready()
    check(' 10 GOTO 10' in p.screen(), 'after RESET, out of a loop: ' + '\n'.join(p.screen()))
    p.type(CLR + 'poke 900,2+64:sys 900\r')         # no instruction
    p.run(1)
    text = '\n'.join(p.terminal.text(r) for r in range(24))
    check('No instruction: 0384 42' in text, text)
    p.ready()
    p.type('print 7\r')
    p.ready()
    check(' 7' in p.screen(), 'after a code that is no instruction')
    done(p)


def pages():
    for number, want in (None, 'READY.'), ('arrow', 'READY.'), ('1', None), ('4', 'THE TIME, AS 093000?'):
        p = on(files=None, start=False)
        card = cardfile.Card.load(p.path)
        p.talk.end()
        card.write(b'PET.TXT', open(os.path.join(pet.HERE, '..', 'banks', 'shared', 'start', 'PET.TXT'), 'rb').read().replace(b'\n', b'\r\n'), 'TXT')
        card.save(p.path)
        p = Pet(card=p.path)
        check('Esc: how this works' in p.terminal.text(1, 40), 'the line: ' + p.terminal.text(1))
        if number is None:
            p.type('print 2')
            p.ready()
            check(p.terminal.text(1, 40) == '', 'the line stays after the first key')
            p.type('\r')
        elif number == 'arrow':                     # an arrow's code begins with an Esc. That is not the key Esc
            p.type(DOWN * 2 + 'print 2')
            p.ready()
            check(p.terminal.text(1, 40) == '' and 'PRINT 2' in p.screen(), 'an arrow as the first key')
            p.type('\r')
            p.ready()
            p.reset()                               # and after RESET, with a program there, the line comes again, and goes again
            p.start()
            check('Esc: how this works' in p.terminal.text(1, 40), 'the line after RESET: ' + p.terminal.text(1))
            p.type('7')
            p.ready()
            check(p.terminal.text(1, 40) == '', 'the line stays after RESET and a key')
        else:
            if number == '4':                       # (Esc works after a RESET too)
                p.type('print 2\r')
                p.ready()
                p.reset()
                p.start()
            p.type('\x1b')
            if number == '1':                       # (a terminal that tells when a key is let go)
                p.run(0.03)
                p.type('\x1b[27;1:3u')
            p.until(lambda: any('To leave:' in p.terminal.text(r) for r in range(24)), 3)
            p.type(' ')
            p.until(lambda: any('or Esc for the PET' in p.terminal.text(r) for r in range(24)), 3)
            p.type(number)
            p.run(9)
        text = '\n'.join(p.screen())
        check(want in text if want else set(p.peek(0x8000, 1000)) <= {32, 81}, f'number {number}: {text}\n' + '\n'.join(p.terminal.text(r) for r in range(24)))
        done(p)


def bare():
    """No card, and a card with no PET.SYS or no PETOURS.ROM."""
    empty = cardfile.Card()
    empty.format()
    path = os.path.join(B, f'pet-{os.getpid()}-empty.img')
    empty.save(path)
    half = os.path.join(B, f'pet-{os.getpid()}-half.img')
    empty.write(b'PET.SYS', build_pet.files()['PET.SYS'], 'PET')
    empty.save(half)
    for card, words in (path, 'A PET needs the card, with PET.SYS in its folder PET'), (half, 'There is no PETOURS.ROM'):
        p = Pet(card=card, start=False)
        p.start(ready=False)
        p.run(6)
        text = '\n'.join(p.terminal.text(r) for r in range(24))
        check(words in text, text)
        p.talk.end()
        os.remove(card)


# A ROM set for the loader to find. It is ours, a page of code, and has nothing of Commodore's but what system.asm looks for: the six bytes at $E0BF
# where a PET waits for a key, page $FE full of $AA, and eight places that are to be changed
THEIRS = '''
        ORG     $B000
        DB      0
        ORG     $C000
TEXT:   DB      'A ROM FROM THE CARD',0
        ORG     $D000
        DB      0
        ORG     $E000
GO:     LDX     #$FF
        TXS
        LDA     #0
        STA     $9E
        STA     $C6
        LDA     #$80
        STA     $C5
        LDA     #>IRQ
        STA     $91
        LDA     #<IRQ
        STA     $90
        LDA     #$3D
        STA     $E813
        LDX     #0
CLR:    LDA     #32
        STA     $8000,X
        STA     $8100,X
        STA     $8200,X
        STA     $8300,X
        INX
        BNE     CLR
COPY:   LDA     TEXT,X
        BEQ     KEY
        AND     #$3F
        STA     $8000,X
        INX
        BNE     COPY
KEY:    CLI
        JMP     $E0BF
IRQ:    LDA     $E812
        PLA
        TAY
        PLA
        TAX
        PLA
        RTI
        ORG     $E0BF
        LDA     $9E
        STA     $A7
        BEQ     *-4
        LDX     $C6
        LDA     $026F
        AND     #$3F
        STA     $8028,X
        INC     $C6
        DEC     $9E
        JSR     $FFE1
        JMP     $E0BF
        ORG     $F000
        DB      0
PASSED: INC     $8050
        RTS
ENTRY:  PHA
        TXA
        PHA
        TYA
        PHA
        JMP     ($0090)
        ORG     $FFD2
        JMP     GO
        ORG     $FFE1
        JMP     PASSED
        ORG     $FFFA
        DW      GO,GO,ENTRY
'''


def machine():
    """What games in machine code do, each in a few lines: what they showed when they were tried here. docs/pet.md"""
    def run(text, n=2, first=''):
        p = on(files={'M.PRG': build_pet.machine_code(text)})
        p.type('load"m",8\r')
        p.ready()
        p.type(CLR + 'sys 4096\r')
        p.run(n)
        return p
    # interrupts off for good, and the keys looked at on the board itself: A is in row 4, its first key
    p = run("""        ORG $1000
        SEI
W:      LDA #4
        STA $E810
        LDA $E812
        EOR #$FF
        STA $83E0
        BEQ W
        STA $83E1
        JMP W""")
    check(p.peek(0x83E1)[0] != 1, 'a key before there was one')
    p.type('a')
    p.run(0.5)
    check(p.peek(0x83E1)[0] == 1 and p.peek(0x83E0)[0] == 0, f'the board with interrupts off: {p.peek(0x83E0, 2).hex()}')
    done(p)
    # an interrupt of its own, which goes on at the address that the game knows, and takes longer than a 60th of a second: the rest has to get on
    for at in 0xE455, 0xE62E:
        p = run(f"""        ORG $1000
        SEI
        LDA #<MINE
        STA $90
        LDA #>MINE
        STA $91
        CLI
MAIN:   INC $1F00
        BNE MAIN
        INC $1F01
        BNE MAIN
        INC $1F02
        JMP MAIN
MINE:   INC $1F03
        LDX #16
W1:     LDY #0
W2:     DEY
        BNE W2
        DEX
        BNE W1
        JMP ${at:X}""", 1)
        before = int.from_bytes(p.peek(0x1F00, 3), 'little'), p.peek(0x1F03)[0]
        p.run(1)
        main, mine = int.from_bytes(p.peek(0x1F00, 3), 'little') - before[0], p.peek(0x1F03)[0] - before[1] & 255
        check(main > 5000 and 20 < mine < 40, f'an interrupt of 20 ms by way of ${at:X}: {mine} a second, and the rest got round {main} times')
        done(p)
    # the whole screen copied in one long piece of code, with a JMP that closes the loop: the clock must go on. And so it must with many calls
    copy = ''.join(f'        LDA ${0x4000 + 40 * n:X},X\n        STA ${0x8000 + 40 * n:X},X\n' for n in range(25))
    for what, body in ('a long loop with a JMP', '        LDX #0\nL2:\n' + copy + '        INX\n        CPX #40\n        BNE L3\n        LDX #0\nL3:     JMP L2'), ('many calls', 'L1:     JSR S\n        JSR S\n        JSR S\n        JMP L1\nS:      LDA $1F00\n        ADC $1F01\n        ADC $1F02\n        STA $1F03\n        RTS'):
        p = run('        ORG $1000\n' + body)
        time = lambda: int.from_bytes(p.peek(0x8D, 3), 'big')
        at = time()
        p.run(2)
        check(0.5 < (time() - at) / 120 < 1.5,     # (an RTS counts as an average: real programs have 0.7 to 1.35)
              f'{what}: the clock counts {(time() - at) / 120:.2f} seconds in one')
        done(p)
    # GET in machine code: the flags say whether there is a key
    p = run("""        ORG $1000
L:      JSR $FFE4
        BEQ L
        STA $83E0
        JMP L""")
    p.type('b')
    p.run(0.5)
    check(p.peek(0x83E0)[0] == 0x42, 'JSR $FFE4, BEQ')
    done(p)


def theirs():
    mem, _ = build_pet.assembled(THEIRS)
    part = lambda a, n: bytes(mem.get(x, 0xAA) for x in range(a, a + n))
    roms = {f'PET{a >> 12:X}000.ROM': part(a, 2048 if a == 0xE000 else 4096) for a in range(0xB000, 0x10000, 0x1000)}
    p = on(files=roms, start=False)
    p.start(ready=False)
    p.run(5)
    check(p.screen()[0] == 'A ROM FROM THE CARD', 'its first line: ' + '\n'.join(p.screen()[:3]) + p.terminal.text(9))
    for c in 'abc':
        p.type(c)
        p.run(.3)
    check(p.screen()[1] == 'ABC' and p.peek(0x8050)[0] == 35, 'keys, and STOP by way of ours: ' + '\n'.join(p.screen()[:3]))
    check(all(p.peek(a)[0] == 0x4C for a in (0xF0D2, 0xF0D5, 0xF143, 0xF193, 0xF19E, 0xF1AE, 0xF1B9, 0xF1C0)), 'the eight places')
    done(p)
    roms['PETE000.ROM'] = bytes(2048)               # another set: ours takes its place
    p = on(files=roms)
    same(p, '*** MICROSOFT BASIC OF 1978 ***')
    done(p)


TESTS = [start, editor, paste, files, keys, signs, programs, games, reset, pages, bare, machine, theirs]
SPEED = [('FOR I=1 TO 1000:NEXT', 'for i=1 to 1000:next'), ('100 sines', 'for i=1 to 100:a=sin(i/10):next'), ('100 roots', 'for i=1 to 100:a=sqr(i):next'),
         ('1000 strings', 'for i=1 to 1000:a$="ab"+"cd":next'), ('100 lines of 30 signs', 'for i=1 to 100:print"abcdefghijklmnopqrstuvwxyz1234":next'),
         ('600 POKEs', 'for i=1 to 600:poke 32968+i,i and 255:next')]


def speed():
    for name, line in SPEED:
        p = on()
        p.type(CLR + 'new\r10 t=ti\r20 ' + line + '\r30 t=ti-t:poke 828,t-256*int(t/256):poke 829,t/256:poke 826,1\rrun')
        p.ready()
        p.type('\r')
        at = p.talk.steps
        p.until(lambda: p.peek(826)[0] == 1, 120)
        took = (p.talk.steps - at) / CLOCK
        p.type(CLR + 'print t;ti-t')
        p.ready()
        jiffies = int.from_bytes(p.peek(828, 2), 'little')
        print(f'{name:24}{took:7.2f} s. TI says {jiffies / 60:6.2f}: {jiffies / 60 / took:.2f} of it')
        done(p)


def main(args):
    os.makedirs(B, exist_ok=True)
    if args == ['--speed']: return speed()
    chosen = [t for t in TESTS if not args or t.__name__ in args]
    def one(t):
        at = time.time()
        try:
            t()
            return t.__name__, '', time.time() - at
        except Exception as e:
            return t.__name__, f'{type(e).__name__}: {e}', time.time() - at
    wrong = 0
    with ThreadPoolExecutor(os.cpu_count()) as pool:
        for name, what, took in pool.map(one, chosen):
            print(f'{name:10} {"ok" if not what else "WRONG: " + what}  ({took:.0f} s)', flush=True)
            wrong += bool(what)
    print(f'{len(chosen) - wrong} of {len(chosen)}')
    return wrong


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
