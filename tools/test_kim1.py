#!/usr/bin/env python3
"""The KIM-1 in ROM bank 11: 6502.bin in the machine's model, with its strict panel and its strict card.

    python3 tools/test_kim1.py              everything, some tests at a time
    python3 tools/test_kim1.py NAME ...     some of the tests: their names are at the end of this file
    python3 tools/test_kim1.py speed        the speed of each instruction, as in docs/kim1.md

The first are the 65C02's own tests, those of tools/test_apple1.py, on this ROM: after every instruction it is held against a
second 65C02 in C. The others press keys and look at digits: tools/kim1.py. tools/test_kim1_games.py plays the games.
"""
import math
import os
import random
import re
import sys
from concurrent.futures import ThreadPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_kim1                                       # noqa: E402
import card as cardfile                                 # noqa: E402
import kim1                                             # noqa: E402
import test_apple1 as core                              # noqa: E402
from asm65 import assemble                              # noqa: E402
from kim1 import Kim, Wrong, TYPED, check, places              # noqa: E402

core.B, core.ROM = kim1.B, kim1.ROM                     # the same tests, with the other ROM
core.REAL = 1000000 * 65 / 61                           # a KIM-1's clock, without what an Apple 1 lost to its memory


def shown(k):
    """The digits, with b and d as B and D."""
    return k.text().upper()


def code(text, at=0x200):
    """6502 code, as bytes."""
    a = assemble(f' ORG ${at:X}\n' + text)
    first, data = a.image()
    assert first == at
    return data, a.names


# ---------------------------------------------------------------- a program that is typed in, run, stopped and gone on with
COUNTER = """
START:  INC $10         ; a program that never looks at a key: only ST can stop it
        BNE START
        INC $11
        JMP START
"""


def keyed(panel):
    """A program that is typed in as fingers do it, run, stopped with ST, gone on with, and looked at."""
    data, _ = code(COUNTER)
    k = Kim(panel=panel)
    k.show(0xF1)                                        # what the book asks for before every program: no decimal mode
    k.press('DA', '00')
    check(shown(k) == '00F1 00', f'$F1: {shown(k)}')
    k.key_in(0x200, data)
    check(k.peek(0x200, len(data)) == data, f'typed in: {k.peek(0x200, len(data)).hex()}')
    k.show(0x203)
    check(shown(k) == f'0203 {data[3]:02X}', f'on show: {shown(k)}')
    k.press('-')
    check(shown(k) == f'0202 {data[2]:02X}', f'one back: {shown(k)}')
    k.go(0x200)
    k.run(300)
    one = k.peek(0x10, 2)
    k.run(300)
    check(k.peek(0x10, 2) != one, 'it does not run')
    k.press('ST')
    k.run(100)
    stopped = k.peek(0x10, 2)
    pc = int(shown(k)[:4], 16)
    check(0x200 <= pc < 0x200 + len(data), f'stopped at {shown(k)}')
    k.run(300)
    check(k.peek(0x10, 2) == stopped, 'it runs on after ST')
    k.show(0x10)                                        # look at what it counted, then PC and GO: on from where it was
    check(shown(k) == f'0010 {stopped[0]:02X}', f'the count: {shown(k)}')
    k.press('PC')
    check(shown(k)[:4] == f'{pc:04X}', f'PC: {shown(k)}')
    k.press('GO')
    k.run(300)
    check(k.peek(0x10, 2) != stopped, 'it did not go on')
    k.press('ST')
    k.close()
    return f'typed in, stopped at ${pc:04X}, and gone on with'


STEPS = """
        LDA #$12        ; 0200
        LDX #$34        ; 0202
        SEC             ; 0204
        JSR SUB         ; 0205
        BNE ON          ; 0208
        BRK
ON:     LDY #$56        ; 020B
        CLC             ; 020D
        BCC ON+2        ; 020E: over and over
SUB:    ADC #1          ; 0210
        RTS             ; 0212
"""


def step(panel):
    """SST: one instruction for each GO, with the registers on show in between; and off again."""
    data, _ = code(STEPS)
    k = Kim(panel=panel)
    k.poke(0x200, data)
    k.press('ST')                                       # (nothing runs: so this is nothing, and not for the next program either)
    k.press('SST')
    check(shown(k).endswith('55'), f'SST is on, and the digits show {shown(k)!r}')
    k.show(0x200)
    seen = []
    for want in 0x202, 0x204, 0x205, 0x210, 0x212, 0x208, 0x20B, 0x20D, 0x20E, 0x20D, 0x20E:
        k.press('GO')
        seen.append(shown(k)[:4])
        check(seen[-1] == f'{want:04X}', f'steps: {seen}, and it should be {want:04X}')
        check(k.peek(0x200, len(data)) == data, f'at {want:04X} the program is not as it was')
        if want == 0x212:
            k.show(0xF3)
            check(shown(k)[:7] == '00F3 14', f'A: {shown(k)}')
            k.press('PC')
    check(k.peek(0xF4, 2) == b'\x56\x34', 'Y and X')
    k.press('SST')
    check(shown(k)[7:] == '', f'SST is off, and the digits show {shown(k)!r}')
    k.poke(0x200, code(COUNTER)[0])
    k.press('ST')
    k.go(0x200)
    k.run(200)
    one = k.peek(0x10, 2)
    k.run(200)
    check(k.peek(0x10, 2) != one, 'with SST off it does not run')
    k.close()
    return '11 steps, with a branch, a JSR and an RTS'


def bad(panel):
    """A code that no 65C02 has stops the program, and so does BRK. RS starts again, and the program is still there."""
    k = Kim(panel=panel)
    k.poke(0x300, bytes.fromhex('A9 77 EA FB 00'))
    k.go(0x300)
    k.run(100)
    check(shown(k)[:4] == '0303' and k.peek(0xF3) == b'\x77', f'a code that is none: {shown(k)}')
    k.poke(0x300, bytes.fromhex('A9 78 EA 00 00'))
    k.go(0x300)
    k.run(100)
    check(shown(k)[:4] == '0305' and k.peek(0xF3) == b'\x78', f'BRK: {shown(k)}')
    k.poke(0x300, bytes.fromhex('78 D8 A2 00 9A 4C 05 03'))     # no interrupts, and the stack at an odd place
    k.go(0x300)
    k.run(100)
    k.reset()
    k.run(500)
    k.press('AD', '0301')
    check(shown(k) == '0301 D8', f'after RS: {shown(k)}')
    k.close()
    return 'BRK, a code that is none, and RS'


# ---------------------------------------------------------------- what programs call
def routines(panel):
    """Each routine of the monitor: with what in A, X, Y and page 0, and what is there afterwards. None: it may be anything."""
    k = Kim(panel=panel)
    if not panel: k.press('AD')
    table = bytes([0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07, 0x7F, 0x6F, 0x77, 0x7C, 0x39, 0x5E, 0x79, 0x71])
    check(bytes(b & 127 for b in k.peek(0x1FE7, 16)) == table, f'the table at 1FE7: {k.peek(0x1FE7, 16).hex()}')

    done = []

    def expect(name, at, a=None, x=None, y=None, z=None, c=None, **kw):
        """Run it from the ROM's own cells: nothing is typed, so page 0 is as the test says."""
        body, names = code(f"""
        LDX #$FF
        TXS
AGAIN:  LDA #{kw.get('A', 0x11)}
        LDX #{kw.get('X', 0x22)}
        LDY #{kw.get('Y', 0x33)}
        JSR ${at:X}
OUT:    PHP
        STA $E0
        STX $E1
        STY $E2
        PLA
        STA $E3
        LDA $1741
        STA $E4
        LDA $1742
        STA $E5
        TSX
        STX $E6
        INC $E8         ; how often it came back. Never 0 again: that would be the 256th time
        BNE *+4
        INC $E8
        LDA $E7
        BNE AGAIN
HERE:   JMP HERE""")
        if not panel: k.run(200)                        # a key of the terminal is down for 8 turns and up for 3, and ST waits for that. Without
                                                        #   this the program was sometimes written over while it still ran
        k.press('ST')
        k.poke(0x200, body)
        k.poke(0xE7, b'\1\0')
        k.go(0x200)
        k.run(50)
        for where, what in kw.get('zero', ()): k.poke(where, what)
        key = kw.get('key')
        if key:
            if panel: k.down(key)
            else: k.type(TYPED[key])
        k.run(kw.get('ms', 60))
        got = k.peek(0xE0, 9)
        lit = k.segments() if kw.get('digits') else None
        if key and panel: k.up()
        check(got[8], f'{name}: it did not come back')
        flags = dict(z=got[3] >> 1 & 1, c=got[3] & 1)
        for what, is_, want in ('A', got[0], a), ('X', got[1], x), ('Y', got[2], y), ('Z', flags['z'], z), ('C', flags['c'], c), ('the stack', got[6], 0xFF):
            check(want is None or is_ == want, f'{name}: {what} is {is_:02X}, not {want if want is None else f"{want:02X}"}')
        if kw.get('digits'): check(lit[:6] == kw['digits'], f'{name}: the digits are {bytes(lit).hex()}')
        if kw.get('ddr') is not None: check(got[4] == kw['ddr'], f'{name}: $1741 is {got[4]:02X}')
        for where, what in kw.get('after', ()):
            check(k.peek(where, len(what)) == what, f'{name}: {where:04X} is {k.peek(where, len(what)).hex()}, not {what.hex()}')
        done.append(name)

    f = lambda text: [table[int(c, 16)] for c in text]
    show = ((0xF9, b'\x3E\xCD\xAB'),)
    expect('SCANDS', 0x1F1F, a=0, z=1, zero=show, digits=f('ABCD3E'), ddr=0, after=show)
    expect('SCANDS, key 7', 0x1F1F, z=0, zero=show, digits=f('ABCD3E'), key='7')
    k.poke(0x4321, b'\x5A')
    expect('SCAND', 0x1F19, a=0, z=1, zero=((0xF9, b'\0\x21\x43'),), digits=f('43215A'), after=((0xF9, b'\x5A\x21\x43'),))
    expect('KEYIN', 0x1F40, a=0, z=1, ddr=0)
    expect('KEYIN, key AD', 0x1F40, z=0, key='AD')
    expect('AK', 0x1EFE, a=0, z=1)
    for key, bit in ('0', 0x40), ('4', 4), ('6', 1), ('7', 0x40), ('C', 2), ('E', 0x40), ('PC', 1):     # a bit for the key's place in its
        expect(f'AK, key {key}', 0x1EFE, a=bit, z=0, key=key)                                           #   row: Horserace takes them apart
    expect('GETKEY', 0x1F6A, a=0x15)
    for key, n in ('0', 0), ('6', 6), ('7', 7), ('D', 13), ('E', 14), ('F', 15), ('AD', 16), ('DA', 17), ('+', 18), ('GO', 19), ('PC', 20):
        expect(f'GETKEY, key {key}', 0x1F6A, a=n, key=key)
    expect('INCPT', 0x1F63, a=0x11, x=0x22, y=0x33)
    expect('$1F4E', 0x1F4E, x=0x0B, y=0x77, A=0x49, X=9, zero=((0xFC, b'\x77'),))
    expect('$1F48', 0x1F48, x=0x0D, y=0x05, A=0x0C, X=11, Y=5)
    expect('$1F3D', 0x1F3D, a=0, z=1, X=0x15, ddr=0)
    expect('INIT1', 0x1E8C, a=0x11, y=0x33, ddr=0)
    expect('CHK', 0x1F91, x=0x22, y=0x33)
    k.press('ST')
    k.close()
    return f'{len(done)} calls: {", ".join(n for n in done if "," not in n)}'


def through(panel):
    """SST does not stop inside the monitor, as on a KIM-1: a JSR into it is one step. And ST in a program that is nearly always
    in there stops when it is out again."""
    data, names = code("""
START:  LDA #$12        ; 0200
        STA $FB         ; 0202
        JSR $1F1F       ; 0204
        INC $10         ; 0207
        JMP START       ; 0209
""")
    k = Kim(panel=panel)
    k.poke(0x200, data)
    k.press('SST')
    k.show(0x200)
    for want in 0x202, 0x204, 0x207, 0x209, 0x200:
        k.press('GO')
        check(shown(k)[:4] == f'{want:04X}', f'{shown(k)}, and it should be {want:04X}')
    k.press('SST', 'GO')
    k.run(100)
    k.press('ST')
    k.run(100)
    check(0x200 <= int(shown(k)[:4], 16) < 0x20C, f'ST: {shown(k)}')
    k.close()
    return 'a JSR $1F1F is one step, and ST stops outside the monitor'


def timers():
    """How long each timer takes, against a KIM-1's: from the store until a loop has seen that it is over. Two ways to look, as programs do."""
    out = []
    for at, count, each in (0x1707, 255, 1024), (0x1747, 20, 1024), (0x1706, 0x30, 64), (0x1746, 255, 64), (0x1705, 200, 8), (0x170D, 200, 8), (0x1704, 250, 1):
        for look in 'BIT $1707', 'BPL W', '', 'LDA $1707', 'BEQ W', '':
            if look.startswith(('B', 'L')) and '$' in look: first = look; continue
            if not look: continue
            k = Kim()
            data, names = code(f"""
        LDA #{count}
A:      STA ${at:X}
W:      {first}
        {look}
B:      BRK""")
            k.poke(0x200, data)
            k.show(0x200)
            k.down('GO')
            check(k.meet(names['A'], 500), 'it did not start')
            one = k.steps()[0]
            k.up()
            check(k.meet(names['B'], 2000), 'the timer never ended')
            share = (k.steps()[0] - one) / kim1.CLOCK * 1e6 / (count * each)
            out.append(share)
            # (1.064 is what a loop that waits costs here. And a wait is a third of a millisecond longer if the digits' turn falls into its end, and that is chance)
            check(0.95 < share < (1.4 if each == 1 else 1.07) + 320 / (count * each), f'${at:X} with {count}: {share:.2f} of the time')
            k.close()
    # what is left can be read, and it goes down
    k = Kim()
    k.poke(0x200, code("""
        LDA #200
        STA $1707
        LDA #0
        STA $1F
L:      LDA #20         ; (SCANDS leaves nothing in A, X and Y)
        STA $1E
M:      JSR $1F1F
        DEC $1E
        BNE M
        LDX $1F
        LDA $1706
        STA $20,X
        INC $1F
        CPX #2
        BNE L
H:      JMP H""")[0])
    k.go(0x200)
    k.run(500)
    left = k.peek(0x20, 3)
    check(200 > left[0] > left[1] > left[2] > 0 and abs((left[0] - left[2]) * 1.024 / (40 * 3.08) - 1) < 0.05, f'what was left: {list(left)}')
    k.press('ST')
    k.close()
    return f'{len(out)} waits, from {min(out):.2f} to {max(out):.2f} of the time they should take'


# ---------------------------------------------------------------- the teletype
def ports():
    """Every way to store that is said to reach the ports, and one that is not: each goes round the six digits, with nothing else that
    reaches them, and all have to stay lit. (By a pointer it is only RAM: the look 61 times a second finds some of it)"""
    def digit(way, seg, n):
        return {'STA nn': f' LDA #0\n STA $1740\n LDA #{n}\n STA $1742\n LDA #{seg}\n STA $1740\n',
                'STX and STY': f' LDX #0\n STX $1740\n LDY #{n}\n STY $1742\n LDX #{seg}\n STX $1740\n',
                'STA nn,X': f' LDX #2\n LDA #0\n STA $173E,X\n LDA #{n}\n STA $1740,X\n LDA #{seg}\n STA $173E,X\n',
                'STA nn,Y': f' LDY #2\n LDA #0\n STA $173E,Y\n LDA #{n}\n STA $1740,Y\n LDA #{seg}\n STA $173E,Y\n',
                'INC': f' LDA #0\n STA $1740\n ' + ('LDA #9\n STA $1742\n' if n == 9 else 'INC $1742\n INC $1742\n') + f' LDA #{seg}\n STA $1740\n',
                'STA (n),Y': f' LDY #0\n LDA #0\n STA (0),Y\n LDY #2\n LDA #{n}\n STA (0),Y\n LDY #0\n LDA #{seg}\n STA (0),Y\n'}[way] + f' LDX #100\nW{n} DEX\n BNE W{n}\n'
    for way in 'STA nn', 'STX and STY', 'STA nn,X', 'STA nn,Y', 'INC', 'STA (n),Y':
        k = Kim()
        k.poke(0, b'\x40\x17')
        k.poke(0x200, code(' LDA #$7F\n STA $1741\nL NOP\n' + ''.join(digit(way, seg, 9 + 2 * n) for n, seg in enumerate((0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D))) + ' JMP L\n')[0])
        k.go(0x200)
        k.run(200)
        lit, text = k.watch(500), k.text()
        good = min(lit) == 1000 and text == '1234 56'
        check(good or way == 'STA (n),Y', f'{way}: {text!r}, lit for {lit} thousandths')
    return 'reached by STA, STX, STY, by INC, and with an index' + (', and by a pointer' if good else f'. By a pointer, as docs/kim1.md says, not: {lit}')


def tele():
    """The other monitor, for a terminal: the manual's commands, and the ones that are new."""
    k = Kim(panel=False)
    k.type('\t', 300)
    k.said()

    def says(typed, want, ms=200):
        k.type(typed, ms)
        got = k.said().replace('\r\n', '\n')
        check(re.fullmatch(want, got), f'{typed!r}: {got!r}')
    says('0200 ', r'0200 \n0200 .. ')
    says('A5.', r'A5\.\n0201 .. ')
    says('10.69.01.85.10.4C.00.02.', r'(..\.\n0\d0\d .. ){8}')
    check(k.peek(0x200, 9) == bytes.fromhex('A51069018510 4C0002'), 'typed in')
    says('\n', r'\n?\n0208 02 ')
    says('200 ', r'200 \n0200 A5 ')
    says('\r', r'\r\n0201 10 ')
    says('F1 ', r'F1 \n00F1 .. ')
    says('00.', r'00\.\n00F2 FF ')
    says('0200 ', r'0200 \n0200 A5 ')
    says('g', r'G')                                     # (small letters are capitals here)
    k.type('\x1a', 200)                                 # Ctrl-Z is ST
    check(re.search(r'\n020[0-8] .. $', k.said()), 'Ctrl-Z')
    # a paper tape out, and in again
    k.poke(0x300, bytes(range(50)))
    says('17F7 ', r'17F7 \n17F7 .. ')
    says('31.03.', r'31\.\n17F8 .. 03\.\n17F9 .. ')
    says('300 ', r'300 \n0300 00 ')
    k.type('Q', 400)
    tape = k.said()
    lines = re.findall(r';[0-9A-F]+', tape)
    check(lines[0].startswith(';18030000010203') and lines[-1] == ';0000030003' and len(lines) == 4, f'Q: {tape!r}')
    k.poke(0x300, bytes(50))
    k.type('L' + ''.join(x + '\r\n' for x in lines), 600)
    check(k.peek(0x300, 50) == bytes(range(50)) and 'ERR' not in k.said(), 'L')
    k.type('L' + lines[0][:-1] + ('0' if lines[0][-1] != '0' else '1') + '\r\n', 400)
    check('ERR' in k.said(), 'L with a wrong sum')
    k.type('\x08', 200)
    check('KIM' in k.said(), 'Backspace')
    # single steps
    k.type('R', 200)
    check('SST ON' in k.said(), 'R')
    k.type('200 G', 200)
    check(k.said().endswith('\n0202 69 '), 'a step')
    k.type('GG', 300)
    check(k.said().endswith('\n0206 4C '), 'two more')
    k.type('RP', 200)
    check('SST OFF' in k.said(), 'R again')
    # a program that reads and prints: each letter the next one. X stays
    k.poke(0x200, code("""
        LDX #$42
L:      JSR $1E5A
        CLC
        ADC #1
        JSR $1EA0
        CPX #$42
        BEQ L
        BRK""")[0])
    k.type('200 G', 200)
    k.said()
    k.type('HAL', 200)
    check(k.said().replace('H', '', 1) in ('IABLM', 'AILBM', 'IABLM'), 'IBM')
    k.type('\x1a', 200)                                 # it waits for a character, and stops there
    check(re.search(r'\n1E5A 2B $', k.said()), 'Ctrl-Z in $1E5A')
    k.type('\x1a', 200)                                 # in the monitor it is nothing, and does not wait for the next program either
    check(k.said() == '', 'Ctrl-Z in the monitor')
    k.type('G', 100)
    k.said()
    k.type('IK', 100)
    check(k.said() == 'IJKL', 'on after Ctrl-Z')
    k.type('\x1a', 200)
    k.type('\t', 400)                                   # and the digits come back
    check(k.text()[:4] == '1E5A', f'Tab: {k.text()}')
    k.close()
    return 'open, store, next, back, G, Ctrl-Z, Q, L, R, P, Tab, and a program that talks'


# ---------------------------------------------------------------- the card
def card():
    """The tape's two programs, with files. The model of the card is a strict one."""
    path = os.path.join(kim1.B, 'test_card.img')
    text = lambda at, data: (';' + (b := bytes([len(data), at >> 8, at & 255]) + data).hex().upper() + f'{sum(b):04X}\n').encode()
    end = b';0000010001'
    files = {'0A.PTP': text(0x300, b'HELLO') + end, '0bsmall.ptp': b'Jim typed this\n' + text(0x310, b'abc').replace(b'\n', b'\r\n'),
             '0CWRONG.PTP': text(0x320, b'xyz').replace(b'78', b'79'), 'README.TXT': b'Not a tape', '0D.TXT': b'nor this'}
    made = build_kim1.new_card(files)
    made.save(path)
    k = Kim(card=path)

    def tape(at, number, want, what, ms=8000):
        k.show(0x17F9)
        k.press('DA', f'{number:02X}')
        k.go(at)
        check(k.until(lambda: k.text()[:4] in ('0000', 'FFFF'), ms), f'{what}: {k.text()}')
        check(k.text()[:4] == want, f'{what}: {k.text()}')
    tape(0x1873, 0x0A, '0000', 'load 0A')
    check(k.peek(0x300, 5) == b'HELLO', '0A')
    tape(0x1873, 0x0B, 'FFFF', 'a tape with no last line')
    check(k.peek(0x310, 3) == b'abc', '0B')
    tape(0x1873, 0x0C, 'FFFF', 'a wrong sum')
    tape(0x1873, 0x0D, 'FFFF', 'no such number')
    k.poke(0x17F5, b'\x34\x02\x01\x00')
    tape(0x1873, 0xFF, '0000', 'FF: the file of EAL, to where SAL says')
    check(k.peek(0x17ED, 2) == (0x234 + 0xDA).to_bytes(2, 'little'), 'the end, at 17ED')
    lander = build_kim1.tape(build_kim1.files()['01LANDER.PTP'])
    check(k.peek(0x234, len(lander)) == bytes(lander[a] for a in sorted(lander)), 'FF')
    tape(0x1873, 0x00, '0000', '00: the first file')
    check(k.peek(0x200, 8) == bytes(lander[a] for a in range(0x200, 0x208)), '00')
    # save: a new file, and over one that is there
    data = bytes(random.Random(1).randrange(256) for _ in range(700))
    k.poke(0x400, data)
    k.poke(0x17F5, bytes.fromhex('0004 BC06'))
    tape(0x1800, 0x20, '0000', 'save 20')
    k.poke(0x17F5, bytes.fromhex('0004 0304'))
    tape(0x1800, 0x0A, '0000', 'save 0A')
    k.poke(0x400, bytes(700))
    tape(0x1873, 0x20, '0000', 'load 20')
    check(k.peek(0x400, 700) == data, 'what was saved is not what comes back')
    tape(0x1800, 0, 'FFFF', 'save 00')
    k.poke(0x17F5, bytes.fromhex('0004 0004'))
    tape(0x1800, 0x21, 'FFFF', 'save nothing')
    # the list
    k.poke(0x17F9, b'\0')
    k.close()
    out = cardfile.Card.load(path + '.out')
    names = [n for _, n, _ in out.files()]
    check(b'20.PTP' in names and names.count(b'0A.PTP') == 1 and b'21.PTP' not in names, f'{names}')
    check(build_kim1.tape(out.read(b'20.PTP')) == {0x400 + i: b for i, b in enumerate(data)}, '20.PTP')
    check(build_kim1.tape(out.read(b'0A.PTP')) == {0x400 + i: b for i, b in enumerate(data[:3])}, '0A.PTP')
    for name, was in files.items():
        if name != '0A.PTP': check(out.read(name.encode()) == was, name)
    for name, was in build_kim1.files().items(): check(out.read(name.encode()) == was, name)
    k = Kim(panel=False, card=path)
    k.type('\t', 200)
    k.said()
    k.type('T', 600)
    names = k.said()
    check('01LANDER.PTP\r\n' in names and '0BSMALL.PTP\r\n' in names and 'README' not in names, f'{names!r}')
    k.close()
    k = Kim(panel=False)                                # no card at all
    k.type('\t', 200)
    k.type('T', 3000)
    check('NO CARD' in k.said(), 'no card')
    k.type('17F9 01.1873 G', 3000)
    k.listen()
    check(k.heard.rstrip()[-7:-3] == 'FFFF', f'load with no card: {k.heard!r}')
    k.close()
    return 'load, save, save over, FF, the list, and what goes wrong'


def basic(panel):
    """Microsoft's BASIC, from the card: the questions it asks, a program, a stop, and SAVE and LOAD."""
    path = os.path.join(kim1.B, f'test_basic{int(panel)}.img')
    build_kim1.new_card().save(path)
    k = Kim(panel=panel, card=path)
    k.show(0x17F9)                                      # from the keypad, as a game: it starts at 0000, which is on show after a load
    k.press('DA', '09')
    k.go(0x1873)
    check(k.until(lambda: k.text()[:4] == '0000', 10000), f'it was not loaded: {k.text()}')
    k.run(200)
    k.press('GO')
    k.run(500)
    k.said()

    def says(typed, want, ms=300):
        k.type(typed, ms)
        got = k.said().replace('\r\n', '\n').replace('\r', '')
        check(re.search(want, got), f'{typed!r}: {got!r}')
    says('\r', r'TERMINAL WIDTH\? $')
    says('\r', r'WANT SIN-COS-TAN-ATN\? $')
    says('Y\r', r'48832 BYTES FREE\n\nKIM BASIC V1.1\nCOPYRIGHT 1978 MICROSOFT\n\nOK\n$')
    lines = ['10 DIM A(20)', '20 FOR I=1 TO 20:A(I)=INT(1000*SIN(I)):NEXT', '30 F=0:FOR I=1 TO 19:IF A(I)<=A(I+1) THEN 50',
             '40 T=A(I):A(I)=A(I+1):A(I+1)=T:F=1', '50 NEXT:IF F THEN 30', '60 FOR I=1 TO 20:PRINT A(I);:NEXT:PRINT',
             '70 A$="KIM":FOR I=1 TO 3:A$=A$+CHR$(48+I)+MID$(A$,I,1):NEXT', '75 PRINT A$,LEN(A$),TAN(ATN(1))',
             '80 INPUT "NAME";N$:PRINT "HELLO ";N$']
    k.type(''.join(x + '\r' for x in lines), 1500)      # as a terminal's program pastes them
    k.said()
    numbers = ' '.join(f'{n:d}' if n < 0 else f' {n:d}' for n in sorted(math.floor(1000 * math.sin(i)) for i in range(1, 21)))
    k.type('RUN\r')
    k.until(lambda: (k.listen(), 'NAME' in k.heard)[1], 60000)
    says('', re.sub(' +', r'\\s+', re.escape(numbers).replace(r'\ ', ' ')) + r'\s+KIM1K2I3M\s+9\s+(1|\.99999999\d)\s+NAME\? $')
    says('ROBB\r', r'HELLO ROBB\n\nOK\n$')
    says('PRINT 2^0.5;1/3;EXP(1);-7/2\x08\x083\r', r'1\.41421356  \.333333333  2\.71828183 -7')
    k.type('SAVE 42\r', 200)
    check(k.until(lambda: (k.listen(), '0000 4C ' in k.heard)[1], 8000), f'SAVE: {k.heard!r}')
    says('G', r'OK\n$')
    says('NEW\r', r'OK\n$')
    says('10 GOTO 10\r', r'')
    says('RUN\r', r'RUN\n$')
    says('X', r'BREAK IN  10\nOK\n$')                   # any key stops a program
    k.type('LOAD 42\r', 200)
    check(k.until(lambda: (k.listen(), '0000 4C ' in k.heard)[1], 8000), f'LOAD: {k.heard!r}')
    says('G', r'LOADED\n$')
    k.type('LIST\r', 1500)
    listed = [x.strip() for x in k.said().replace('\r', '').split('\n')]
    check([x.replace(' ', '') for x in lines] == [x.replace(' ', '') for x in listed if x[:1].isdigit()], f'LIST: {listed}')
    k.type('LOAD 43\r', 4000)
    check('FFFF' in k.said(), 'LOAD of nothing')
    says('0 G', r'OK\n$')                               # and the program that was there still is
    says('LIST 80\r', r'80 INPUT')
    k.close()
    return 'loaded from the card, a sort, strings, INPUT, a key that stops, SAVE and LOAD'


TESTS = {
    'functional': core.functional, 'extended': core.extended, 'decimal': core.decimal,
    **{f'fuzz{n}': (lambda n=n: core.fuzz(n)) for n in range(1, 5)},
}
for name in 'keyed', 'step', 'through', 'bad', 'routines', 'basic':        # all of these with a panel, and with the terminal for one
    TESTS[name] = lambda f=globals()[name]: f(True)
    TESTS[name + '_t'] = lambda f=globals()[name]: f(False)
TESTS.update(timers=timers, ports=ports, tele=tele, card=card)


def main():
    kim1.setup()
    args = sys.argv[1:]
    if args[:1] == ['speed']:
        del sys.argv[2:]
        return core.speed()
    names = args or list(TESTS)
    if set(names) & {'functional', 'extended', 'decimal'}: core.dormann()

    def one(name):
        try:
            return name, True, TESTS[name]()
        except Wrong as e:
            return name, False, str(e)
        except core.Wrong as e:
            return name, False, str(e)
        except Exception as e:
            return name, False, repr(e)
    bad = 0
    with ThreadPoolExecutor(os.cpu_count()) as pool:
        for name, ok, what in pool.map(one, names):
            print(f'{name:<12}{"ok   " if ok else "WRONG"}  {what}'.replace('Apple 1', 'KIM-1'), flush=True)
            bad += not ok
    print(f'{len(names) - bad} of {len(names)} passed')
    return bad


if __name__ == '__main__':
    sys.exit(main())
