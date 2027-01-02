"""A KIM-1 for tests: 6502.bin in the machine's model, with fingers on its keys and eyes on its digits.

    k = Kim(panel=True)             it is on, and the monitor shows its digits. panel=False: the terminal is the panel
    k.press('AD', '0', '2')         keys, one after the other, each 60 thousandths of a second down and 60 up
    k.text()                        what the digits show, as text: '0200 A9'
    k.said()                        what was sent to the terminal since the last time

tools/test_kim1.py and tools/test_kim1_games.py use it. tools/kim1_bench.c is what it talks to."""
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import places                                           # noqa: E402

B = os.path.join(places.KIM1, 'build')
ROM = places.rom('6502.bin')
CLOCK = 7372800                                         # the machine's steps in a second

KEYS = {**{f'{n:X}': n for n in range(16)}, 'AD': 16, 'DA': 17, '+': 18, 'GO': 19, 'PC': 20, 'ST': 21, 'SST': 22, '-': 23}
TYPED = {**{f'{n:X}': f'{n:X}' for n in range(16)}, 'AD': 'n', 'DA': 'v', '+': '+', 'GO': 'g', 'PC': 'p', 'ST': 's', 'SST': 'r', '-': '-'}
SEGMENTS = {0x3F: '0', 0x06: '1', 0x5B: '2', 0x4F: '3', 0x66: '4', 0x6D: '5', 0x7D: '6', 0x07: '7', 0x7F: '8', 0x6F: '9', 0x77: 'A', 0x7C: 'b',
            0x39: 'C', 0x5E: 'd', 0x79: 'E', 0x71: 'F', 0x00: ' ', 0x40: '-', 0x08: '_', 0x73: 'P', 0x38: 'L', 0x50: 'r', 0x54: 'n', 0x5C: 'o',
            0x78: 't', 0x76: 'H', 0x3E: 'U', 0x1C: 'u', 0x6E: 'y', 0x3D: 'G', 0x74: 'h', 0x04: 'i', 0x1E: 'J', 0x58: 'c', 0x30: 'I'}


class Wrong(Exception):
    pass


def check(ok, what):
    if not ok:
        raise Wrong(what)


def setup():
    """Build the bench, if it is older than what it is made of."""
    os.makedirs(B, exist_ok=True)
    steps = os.path.join(ROOT, 'build', 'steps.h')
    made_of = [os.path.join(HERE, 'steps.py'), os.path.join(ROOT, 'gal', 'steps.txt')]
    if not os.path.exists(steps) or os.path.getmtime(steps) < max(map(os.path.getmtime, made_of)):
        subprocess.run([sys.executable, os.path.join(HERE, 'steps.py'), 'model'], check=True, stdout=subprocess.DEVNULL)
    model = os.path.join(HERE, 'model.c')
    for name, more in ('kim1_bench', []), ('apple1_bench', ['-DKIM1']):
        source, bench = os.path.join(HERE, name + '.c'), os.path.join(B, name.replace('apple1_', ''))
        if not os.path.exists(bench) or os.path.getmtime(bench) < max(map(os.path.getmtime, (source, model, steps))):
            subprocess.run(['cc', '-O2', '-w', *more, '-o', bench, source], check=True)
    if not os.path.exists(ROM[:-4] + '.json'):
        subprocess.run([sys.executable, os.path.join(HERE, 'asm.py'), ROM[:-4] + '.asm', '--set', 'STDISK', '--set', 'STSTREAM'], check=True, stdout=subprocess.DEVNULL)
    names = json.load(open(ROM[:-4] + '.json'))
    open(os.path.join(B, 'rom.cfg'), 'w').write(''.join(f'{k}={v}\n' for k, v in names['symbols'].items()))
    open(os.path.join(B, 'rom.watch'), 'w').write('\n'.join(names['watch']) + '\n')


class Screen:
    """A terminal's: 24 lines of 80, as far as the ROM uses one."""
    def __init__(self):
        self.lines, self.x, self.y, self.rest = [[' '] * 80 for _ in range(24)], 0, 0, ''

    def put(self, text):
        text = self.rest + text
        self.rest = ''
        while text:
            if text[0] == '\x1b':
                m = re.match(r'\x1b\[([?0-9;]*)([A-Za-z])', text)
                if not m:
                    self.rest = text
                    return
                n, what = m.groups()
                if what == 'J': self.lines = [[' '] * 80 for _ in range(24)]
                elif what == 'H':
                    y, x = (n.split(';') + ['1', '1'])[:2] if n else ('1', '1')
                    self.y, self.x = int(y) - 1, int(x) - 1
                text = text[m.end():]
                continue
            c, text = text[0], text[1:]
            if c == '\r': self.x = 0
            elif c == '\n':
                self.y += 1
                if self.y == 24:
                    self.lines, self.y = self.lines[1:] + [[' '] * 80], 23
            elif c >= ' ':
                if self.x < 80: self.lines[self.y][self.x] = c
                self.x += 1

    def digits(self):
        """The segments of the eight digits, from where the ROM draws them."""
        out = []
        for d in range(8):
            x = 2 + 4 * d + (d >= 4) * 2 + (d >= 6) * 4 - (d >= 6) * 0
            top, mid, low = (''.join(self.lines[y][x:x + 3]) for y in (1, 2, 3))
            out.append(sum(bit for bit, on in ((1, top[1] == '_'), (2, mid[2] == '|'), (4, low[2] == '|'), (8, low[1] == '_'),
                                               (16, low[0] == '|'), (32, mid[0] == '|'), (64, mid[1] == '_')) if on))
        return out

    def text(self):
        return '\n'.join(''.join(line).rstrip() for line in self.lines).rstrip()


class Kim:
    def __init__(self, panel=True, card=None, power=True, seed=1, rom=ROM):
        env = dict(os.environ, BENCH_SEED=str(seed), BENCH_CHOSEN=re.search(r'^AGAIN1=(\d+)', open(os.path.join(B, 'rom.cfg')).read(), re.M)[1])
        if rom == ROM: env['MODEL_WATCH'] = os.path.join(B, 'rom.watch')
        self.card = None
        if card is not None:                            # a path to an image. What the machine wrote is in card + '.out' after close
            env.update(MODEL_CARD=card, MODEL_CARD_OUT=card + '.out')
        self.p = subprocess.Popen([os.path.join(B, 'kim1_bench'), rom], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, env=env)
        self.panel, self.screen, self.heard = panel, Screen(), ''
        self.do(f'panel {int(panel)}')
        if power:
            self.do('power')
            self.choose()
            self.run(400)

    def do(self, line):
        try:
            self.p.stdin.write(line + '\n')
            self.p.stdin.flush()
        except BrokenPipeError:
            pass
        answer = self.p.stdout.readline()
        if not answer:
            raise Wrong(f'the machine stopped at "{line[:60]}": ' + self.p.stderr.read()[-500:])
        return answer.strip()

    def close(self):
        """Switch off. What the model found wrong with the card, or with the ROM, is an error."""
        _, err = self.p.communicate()
        check(not err.strip(), err.strip()[:500])

    def choose(self, key='2'):
        """The menu asks which computer. The 2 of the panel, or of the terminal, is the KIM-1."""
        self.run(30)
        if self.panel: self.press(key)
        else: self.type(key)

    def reset(self):
        """RS, and the KIM-1 again."""
        self.do('reset')
        self.choose()

    def run(self, ms): self.do(f'run {ms * 1000}')

    def listen(self):
        new = bytes.fromhex(self.do('said')).decode('latin-1')
        self.heard += new
        self.screen.put(new)

    def said(self):
        self.listen()
        out, self.heard = self.heard, ''
        return out

    def type(self, text, ms=0):
        self.do('type ' + text.encode('latin-1').hex())
        if ms: self.run(ms)

    def down(self, key): self.do(f'down {KEYS[key]}')
    def up(self): self.do('up')

    def press(self, *keys, ms=60):
        """Press keys, as strings. '0200' is four of them."""
        for key in keys:
            for one in [key] if key in KEYS else key:
                if self.panel:
                    self.down(one)
                    self.run(ms)
                    self.up()
                    self.run(ms)
                else:
                    self.type(TYPED[one], 270)     # (eight turns down and three up, and a turn is longer in a busy program)

    def segments(self):
        """The eight digits, a byte each. Bit 7 is the point, and a KIM-1 has none."""
        if self.panel:
            return list(bytes.fromhex(self.do('digits').split()[0]))
        self.listen()
        return self.screen.digits()

    def text(self):
        t = ''.join(SEGMENTS.get(b, '?') for b in self.segments())
        return (t[:4] + ' ' + t[4:6] + ' ' + t[6:]).rstrip() if t[6:].strip() else t[:4] + ' ' + t[4:6]

    def peek(self, at, n=1): return bytes.fromhex(self.do(f'peek {at:X} {n}'))
    def poke(self, at, data): self.do(f'poke {at:X} {bytes(data).hex()}')
    def meet(self, at, ms=1000): return self.do(f'meet {at:X} {ms * 1000}') == 'yes'
    def steps(self): return [int(x) for x in self.do('steps').split()]
    def watch(self, ms): return [int(x) for x in self.do(f'watch {ms * 1000}').split()]

    def until(self, what, ms=3000, step=20):
        """Run until what() is true."""
        for _ in range(int(ms / step)):
            if what(): return True
            self.run(step)
        return bool(what())

    def show(self, address):
        self.press('AD', f'{address:04X}')

    def key_in(self, address, data):
        """Put a program in as fingers do: AD, the address, DA, and then a byte and + for each."""
        self.show(address)
        self.press('DA')
        for b in data:
            self.press(f'{b:02X}', '+')

    def go(self, address=None):
        if address is not None: self.show(address)
        self.press('GO')
