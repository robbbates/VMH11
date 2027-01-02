#!/usr/bin/env python3
"""CP/M-65 in ROM bank 11, on the machine's model: boot.asm, bios.asm, its BDOS and the programs from the card.

    python3 tools/test_cpm65.py                 everything: a minute
    python3 tools/test_cpm65.py files apart     only these
    python3 tools/test_cpm65.py --speed         how long some things take

Every session types at the real programs and reads what they answer. What they wrote is taken off the card with tools/cpm65.py, which knows nothing of
the BDOS, and the other way round."""
import os
import random
import re
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor

import card as cardfile
import cpm65
import harness_talk
import places

HERE = os.path.dirname(os.path.abspath(__file__))
B = os.path.join(HERE, '..', 'build')


class Wrong(Exception):
    pass


def check(ok, what):
    if not ok: raise Wrong(what)


class Screen:
    """A VT100 of 24 lines, as much of it as is used here."""
    def __init__(self):
        self.g, self.r, self.c, self.held = [[' '] * 80 for _ in range(24)], 0, 0, b''

    def feed(self, data):
        data, i = self.held + data, 0
        self.held = b''
        while i < len(data):
            b = data[i]
            if b == 27 and data[i + 1:i + 2] == b'c':
                self.__init__()
                i += 2
                continue
            if b == 27:
                m = re.match(rb'\x1b\[([0-9;?]*)([A-Za-z])', data[i:])
                if not m:
                    self.held = data[i:]
                    return
                i += m.end()
                n, what = [int(x or 0) for x in m[1].strip(b'?').split(b';')], m[2].decode()
                if what == 'H': self.r, self.c = ([max(n[0], 1) - 1, max(n[1], 1) - 1] if len(n) > 1 else [max(n[0], 1) - 1, 0])
                elif what == 'J': self.g = [[' '] * 80 for _ in range(24)]
                elif what == 'K': self.g[self.r][self.c:] = [' '] * (80 - self.c)
                elif what == 'L': self.g = (self.g[:self.r] + [[' '] * 80] + self.g[self.r:])[:24]
                elif what == 'M': self.g = self.g[:self.r] + self.g[self.r + 1:] + [[' '] * 80]
                else: check(what in 'mhl', f'Esc [ {m[1]} {what} was sent')
                continue
            i += 1
            if b == 13: self.c = 0
            elif b == 8: self.c = max(0, self.c - 1)
            elif b == 10: self.down()
            elif b >= 32:
                if self.c == 80:
                    self.c = 0
                    self.down()
                self.g[self.r][self.c] = chr(b)
                self.c += 1

    def down(self):
        if self.r == 23: self.g = self.g[1:] + [[' '] * 80]
        else: self.r += 1

    def lines(self):
        return [''.join(row).rstrip() for row in self.g]


class Cpm:
    """One that is switched on, with CP/M-65 chosen. files: these are on its drive too."""
    n = 0

    def __init__(self, files=None, page=False, system=True):
        Cpm.n += 1
        self.path = os.path.join(B, f'cpm65-{os.getpid()}-{Cpm.n}.img')
        card = cardfile.Card()
        card.format()
        if system: cpm65.put(card)
        for name, data in (files or {}).items(): cpm65.drive(card).write(name, data)
        if page: card.write(b'CPM65.TXT', open(os.path.join(HERE, '..', 'banks', 'shared', 'start', 'CPM65.TXT'), 'rb').read().replace(b'\n', b'\r\n'), 'TXT')
        card.save(self.path)
        self.talk, self.screen = harness_talk.Talk('6502', card=self.path, card_out=self.path + '.out'), Screen()
        self.talk.quiet(0.3)
        self.talk.type('4')

    def up(self):
        self.say(self.talk.wait('A>', 10))
        return self

    def say(self, got):
        self.screen.feed(got)
        return got.decode('latin-1').replace('\r', '')

    def do(self, line, seconds=60, end='\nA>'):
        """Type a line, and give what came until the next A>, or that other end."""
        self.talk.type(line + '\r')
        return self.say(self.talk.wait(end, seconds))

    def keys(self, keys, gap=0.6):
        self.talk.type(keys)
        return self.say(self.talk.quiet(gap, 60))

    def off(self):
        """Switch off. Gives the drive as the card has it now: {name: bytes}"""
        wrong = self.talk.end()
        card = cardfile.Card.load(self.path + '.out')
        for path in self.path, self.path + '.out': os.remove(path)
        check(not wrong, wrong)
        return {name: data for name, data in cpm65.drive(card).files().items()}


def start():
    c = Cpm(page=True)
    check('Esc: how this works' in c.say(c.talk.quiet(0.3)), 'no line above')
    page = c.keys('\x1b', 1.5)
    check("David Given's CP/M for the 6502" in page and 'A number, or Esc' in page, page)
    c.talk.type('6')
    c.say(c.talk.wait('ASM     COM', 15))
    c.talk.reset()                              # RESET brings the menu back, and a 4 CP/M
    check('4  CP/M-65' in c.say(c.talk.quiet(0.3)), 'no menu after RESET')
    c.talk.type('4')
    c.up()
    check('HELLO    ASM' in c.do('DIR'), 'DIR')
    c.do('COPY HELLO.ASM B:HELLO.ASM')          # a drive that is not there has no files, and takes none
    c.talk.type('B:\rDIR\r')
    c.say(c.talk.quiet(1))
    check(c.screen.lines()[c.screen.r] == 'B>' and 'HELLO' not in ''.join(c.screen.lines()[c.screen.r - 3:]), 'B:')
    c.do('A:')
    check('Hello, world!' in c.do('TYPE HELLO.ASM'), 'A: after B:')
    c.off()
    none = Cpm(system=False)
    check('No CP/M-65 on the card' in none.say(none.talk.quiet(1)), 'a card without it')
    none.off()
    return 'the page, a number on it, RESET, a drive that is not there, and a card without CP/M-65'


def files():
    """Files of every length that could matter, each way; and what a RESET leaves"""
    r, want = random.Random(5), {}
    for n in 1, 127, 128, 129, 2048, 16383, 16384, 16385, 40000:
        want[f'R{n}.BIN'] = bytes(r.randrange(256) for _ in range(n)).ljust(-(-n // 128) * 128, b'\0')
    c = Cpm(want).up()
    for n in 1, 129, 16385, 40000:
        check('rror' not in c.do(f'COPY R{n}.BIN C{n}.BIN'), 'COPY')
        want[f'C{n}.BIN'] = want[f'R{n}.BIN']
    c.do('REN NEW.BIN=R129.BIN')
    c.do('ERA R127.BIN')
    want['NEW.BIN'] = want.pop('R129.BIN')
    del want['R127.BIN']
    c.talk.reset()
    c.talk.quiet(0.3)
    c.talk.type('4')
    c.up()
    listed = c.do('LS *.BIN')
    for name, data in want.items():
        check(f'{len(data) if len(data) < 65536 else 65535:6} {name[:-4]:8}BIN' in listed, f'{name} in LS\n{listed}')
    got = c.off()
    got = {n: d for n, d in got.items() if n.endswith('.BIN')}
    check(got == want, {n: (len(got.get(n, b'')), len(want.get(n, b''))) for n in {*got, *want} if got.get(n) != want.get(n)})
    return f'{len(want)} files, copied, renamed and erased, and read after a RESET'


def long():
    """A text that has the blocks 255, 256 and 257: TYPE has to show its end. The BDOS as it came took block 256 for the end"""
    filler = {'FILLER.BIN': b'f' * (2048 * 118)}
    text = b''.join(b'line %d\r\n' % i for i in range(4000))
    c = Cpm({**filler, 'LONG.TXT': text + b'\x1a' * (128 - len(text) % 128)}).up()
    d = cpm65.drive(cardfile.Card.load(c.path))
    used = [e[16 + 2 * i] | e[17 + 2 * i] << 8 for e in d.entries() if e[0] != 0xE5 and e[1:9] == b'LONG    ' for i in range(8)]
    check(256 in used, f'this does not test it: {min(used)} to {max(used)}')
    got = c.do('TYPE LONG.TXT', 100)
    check([x for x in got.split('\n') if x.startswith('line')] == text.decode().split('\r\n')[:-1], got[-300:])
    c.off()
    return f'a text of {len(text) // 1024}K that goes over block 256'


def languages():
    def asm():
        c = Cpm().up()
        check('unfinished' not in (got := c.do('ASM HELLO.ASM H.COM')), got)
        check('Hello, world!' in c.do('H'), 'H')
        check('Hello' in c.do('SUBMIT DEMO', end='world!') + c.say(c.talk.wait('\nA>', 30)), 'SUBMIT')
        check(cpm65.is_6502('H.COM', c.off()['H.COM']), 'what ASM made is no program for CP/M-65')

    def basic():
        c = Cpm().up()
        def ready(line):                        # (what is typed while this BASIC prints is lost: it looks for Ctrl-C there)
            got = c.do(line, end='Ready')
            c.say(c.talk.quiet(0.2))
            return got
        ready('ATBASIC')
        for line in '10 FOR I=1 TO 3', '20 PRINT I*I;" ";', '30 NEXT I': c.keys(line + '\r', 0.1)
        check('1 4 9 ' in ready('RUN'), 'RUN')
        ready('SAVE "T.BAS"')
        ready('NEW')
        ready('LOAD "T.BAS"')
        check('1 4 9 ' in ready('RUN'), 'RUN after LOAD')
        c.do('DOS')
        check('T.BAS' in c.off(), 'T.BAS is not on the card')

    def forth():
        c = Cpm().up()
        c.do('LBFORTH', end='OK')
        # all of it at once, while it prints: each key has to come, and once
        check('49' in c.do(': SQ DUP * ; 7 SQ .', end='49'), 'SQ')
        c.say(c.talk.quiet(0.3))
        c.do('BYE')
        c.off()

    def pascal():
        c = Cpm().up()
        check('Compilation successful' in (got := c.do('PINT PASC.OBB HELLO.PAS H.OBP')), got)
        check('Success' in (got := c.do('PLOAD H.OBP H.OBB')), got)
        check('Hello from Pascal!' in (got := c.do('PINT H.OBB')), got)
        c.off()
    with ThreadPoolExecutor(4) as pool:
        for job in [pool.submit(what) for what in (asm, basic, forth, pascal)]: job.result()
    return 'the assembler, SUBMIT, BASIC, Forth and Pascal: each makes something and runs it'


def screen():
    """The driver SCREEN, with the two editors"""
    c = Cpm().up()
    c.keys('DS HELLO.ASM\r', 2)
    c.keys('\x1b[B\x1b[B')
    c.keys('abc\r')
    at = c.screen.lines()
    check('abc' in at and at.index('start:') == at.index('abc') - 2, '\n'.join(at))
    c.keys('\x0bs', 1.5)
    c.keys('\x0bq', 1.5)
    c.keys('\r')
    c.keys('QE\r', 1.5)
    c.keys('iHello there\rsecond line\x1b')
    c.keys(':w T.TXT\r', 1.5)
    c.keys('\r')
    check(c.screen.lines()[:2] == ['Hello there', 'second line'], '\n'.join(c.screen.lines()))
    c.keys(':q\r', 1.5)
    got = c.off()
    check(got['T.TXT'].startswith(b'Hello there') and b'second line' in got['T.TXT'], got['T.TXT'])
    check(b'#<message\r\nabc\r\n' in got['HELLO.ASM'], got['HELLO.ASM'])
    return 'DwarfStar and QE: what they show, and what they write'


def apart():
    """No program of the one CP/M gets on to a drive of the other. And neither sees the other's files"""
    path = os.path.join(B, f'cpm65-{os.getpid()}-apart.img')
    z80 = os.path.join(places.CPM, '..', 'cpm-disk')
    theirs = next(os.path.join(root, n) for root, _, names in os.walk(z80) for n in sorted(names) if n.upper().endswith('.COM'))
    ours = os.path.join(cpm65.FILES, 'LS.COM')
    run = lambda *a: subprocess.run([sys.executable, os.path.join(HERE, a[0]), *a[1:]], capture_output=True, text=True)
    run('cpm65.py', 'card', path)
    run('card.py', 'cpm', path)
    for where, file, ok in ('CPM65:', ours, True), ('CPM65:', theirs, False), ('E:', ours, False), ('E:', theirs, True):
        out = run('card.py', 'add', path, where, file)
        check((out.returncode == 0) == ok, f'{file} on to {where}: {out.stdout}{out.stderr}')
    listed = run('card.py', 'list', path).stdout
    check('CPM65:LS.COM' in listed and 'E:LS.COM' not in listed and f'E:{os.path.basename(theirs).upper()}' in listed, listed)
    for p in path, path + '.LICENSE.txt', path + '.CPM65-LICENSE.txt': os.remove(p)
    wrong = [os.path.join(root, n) for root, _, names in os.walk(z80) for n in names if cpm65.is_6502(n, open(os.path.join(root, n), 'rb').read())]
    check(not wrong, wrong)
    return 'a program for the other CP/M is refused, both ways'


def speed():
    c = Cpm().up()
    for what in 'DIR', 'LS', 'STAT', 'COPY LS.COM X.COM', 'ASM HELLO.ASM H.COM', 'H', 'PINT PASC.OBB HELLO.PAS H.OBP':
        t = c.talk.seconds
        c.do(what)
        print(f'{what:30} {c.talk.seconds - t:6.1f} s')
    c.off()


TESTS = [start, files, long, languages, screen, apart]


def one(test):
    t = time.time()
    try:
        return True, f'ok    {test.__name__:10} {test()} ({time.time() - t:.0f} s)'
    except (Wrong, harness_talk.NotSaid) as e:
        return False, f'WRONG {test.__name__:10} {e}'


def main(args):
    os.makedirs(B, exist_ok=True)
    if args == ['--speed']: return speed()
    tests = [t for t in TESTS if not args or t.__name__ in args]
    if len(tests) < len(args): raise SystemExit(__doc__)
    import harness_vmh11
    harness_vmh11.build()
    with ThreadPoolExecutor(4) as pool:
        out = [(print(said, flush=True), ok)[1] for ok, said in pool.map(one, tests)]
    print('PASS' if all(out) else 'WRONG')
    sys.exit(not all(out))


if __name__ == '__main__':
    main(sys.argv[1:])
