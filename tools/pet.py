"""A PET for tests: 6502.bin in the machine's model, with a terminal at it that understands what the ROM sends, and a card with PET.SYS.

    p = Pet()                       it is on, the menu has been answered with 3, and READY. stands there
    p.type('print 2+2\\r')           as a person types: small letters are the PET's letters
    p.ready()                       wait until BASIC waits again
    p.screen()                      the PET's screen from its memory, 25 lines of text
    p.shown()                       what the terminal shows of it: the same, if all is well
    p.peek(32768, 40)               its memory

tools/test_pet.py uses it."""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_pet                                        # noqa: E402
import harness_talk                                     # noqa: E402

CLOCK = 7_372_800


class Terminal:
    """A VT100, as far as the ROM uses one. A place on it is (the bytes of its sign, True if in reverse)."""
    def __init__(self, rows=24, columns=80):
        self.rows, self.columns = rows, columns
        self.clear()
        self.rest, self.answers = b'', b''

    def clear(self):
        self.at = {}
        self.row = self.column = 0
        self.reverse = self.utf8 = False

    def feed(self, data):
        data = self.rest + data
        i = 0
        while i < len(data):
            c = data[i]
            if c == 27:
                m = re.compile(rb'\x1b(?:\[([?=]?)([0-9;]*)([@-~])|%([@G])|([^\[%]))', re.S).match(data, i)
                if not m:
                    break
                i = m.end()
                if m[5] == b'c':
                    self.clear()
                elif m[4]:
                    self.utf8 = m[4] == b'G'
                elif m[3] and not m[1]:
                    n = [int(x or 0) for x in m[2].split(b';')]
                    if m[3] == b'H':
                        self.row = min(max(n[0], 1), self.rows) - 1
                        self.column = min(max(n[1] if len(n) > 1 else 1, 1), self.columns) - 1
                    elif m[3] == b'm':
                        self.reverse = n[0] == 7
                    elif m[3] == b'K':
                        for x in range(self.column, self.columns): self.at.pop((self.row, x), None)
                    elif m[3] == b'n':
                        self.answers += b'\x1b[%d;%dR' % (self.row + 1, self.column + 1)
                continue
            n = 1
            if self.utf8 and c >= 0xC0:
                n = 2 if c < 0xE0 else 3 if c < 0xF0 else 4
                if i + n > len(data): break
            if c == 13: self.column = 0
            elif c == 10: self.row = min(self.row + 1, self.rows - 1)
            elif c >= 32:
                self.at[self.row, self.column] = data[i:i + n], self.reverse
                self.column = min(self.column + 1, self.columns - 1)
            i += n
        self.rest = data[i:]

    def text(self, row, first=0, last=80):
        return b''.join(self.at.get((row, x), (b' ', False))[0] for x in range(first, last)).decode('latin-1').rstrip()


class Pet:
    def __init__(self, card=None, rows=24, start=True, files=None, card_out=None, answers=True, seed=1):
        self.path = card or os.path.join(HERE, '..', 'build', f'pet-{os.getpid()}.img')
        if not card:
            os.makedirs(os.path.dirname(self.path), exist_ok=True)
            build_pet.new_card(files).save(self.path)
        self.terminal, self.answers = Terminal(rows), answers
        self.talk = harness_talk.Talk('6502', card=self.path, card_out=card_out, seed=seed)
        if start:
            self.start()

    def start(self, ready=True):
        self.until(lambda: 'RESET comes back here.' in ''.join(self.terminal.text(r) for r in range(12)), 2)
        self.type('3')
        if ready:
            self.until(lambda: self.peek(0xFE2E)[0] == 1, 6)        # PET.SYS is in the memory,
            self.until(lambda: self.peek(0xFE2E)[0] == 0, 12)       #   and has begun
            self.ready(6)

    def order(self, *words):
        out = self.talk.order(' '.join(map(str, words)))[1]
        self.terminal.feed(out)
        while self.answers and self.terminal.answers:
            a, self.terminal.answers = self.terminal.answers, b''
            self.order('type', 0, 0, a.hex())
        return out

    def type(self, keys):
        self.order('type', 0, 0, (keys.encode('latin-1') if isinstance(keys, str) else keys).hex())

    def run(self, seconds):
        """The machine runs for so long."""
        end = self.talk.steps + int(seconds * CLOCK)
        while self.talk.steps < end:
            self.order('wait', min(end - self.talk.steps, CLOCK // 50), 0, '00ff00ff00')

    def until(self, what, seconds=10):
        end = self.talk.steps + int(seconds * CLOCK)
        while not what():
            if self.talk.steps > end:
                raise harness_talk.NotSaid('it did not happen in time. The screen:\n' + '\n'.join(self.terminal.text(r) for r in range(self.terminal.rows)))
            self.run(0.02)

    def ready(self, seconds=10):
        """Until BASIC waits for a line: its cursor flashes, and no key is on its way"""
        self.run(0.06)
        for _ in range(2):
            self.until(lambda: self.peek(0xA7)[0] == 0 and self.peek(0x9E)[0] == 0 and self.peek(0xFE2C)[0] == self.peek(0xFE2D)[0], seconds)
            self.run(0.03)

    def peek(self, at, n=1):
        return bytes.fromhex(self.raw('peek', at, n))

    def raw(self, *words):
        self.talk.model.stdin.write(' '.join(map(str, words)).encode() + b'\n')
        self.talk.model.stdin.flush()
        return self.talk.model.stdout.readline().split()[3].decode()

    def reset(self):
        self.order('reset')
        self.terminal.clear()           # (the ROM sends ESC c, and the model keeps that to itself: clean.asm)

    def signs(self):
        """What the 25 lines of the PET's screen should look like on the terminal: 25 rows of (bytes, reverse)"""
        screen, first, second = self.peek(0x8000, 1000), self.peek(0x9400, 256), self.peek(0x9500, 256)
        utf = self.peek(0xFEA9)[0]
        out = []
        for c in screen:
            b = bytes([first[c]])
            if utf and b[0] >= 0x80:
                b = (b'' if b[0] >= 0xC0 else b'\xf0\x9f' if b[0] >= 0xA8 else b'\xe2') + b + bytes([second[c]])
            out.append((b, c >= 128))
        return [out[i:i + 40] for i in range(0, 1000, 40)]

    def agrees(self):
        """Does the terminal show what is in the screen's memory? '' if so, or where not. (The cursor may have changed just now: then once more)"""
        if not self.differs(): return ''
        self.run(0.05)
        return self.differs()

    def differs(self):
        top = self.peek(0xFE65)[0]
        signs = self.signs()
        for row in range(self.peek(0xFE66)[0]):
            for x in range(40):
                there = self.terminal.at.get((row, x), (b' ', False))
                if there != signs[row + top][x]: return f'line {row + top}, column {x}: {there}, and in memory {signs[row + top][x]}'
        return ''

    def screen(self):
        out = []
        m = self.peek(0x8000, 1000)
        for r in range(25):
            line = ''
            for c in m[40 * r:40 * r + 40]:
                c &= 127
                line += chr(c + 64) if c < 32 else chr(c) if c < 64 else '~'
            out.append(line.rstrip())
        return out

    def end(self):
        self.talk.end()
        if '/build/pet-' in self.path: os.remove(self.path)
