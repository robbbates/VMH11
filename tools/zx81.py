"""The ZX81's ROM bank for tests: zx81.bin in the machine's model, with a terminal and a card, and a second ZX81 beside it.

    m = Machine({'GAME.P': bytes})          power on, with these files on the card and ZX81.ROM. rom=False: without that.
                                            text=bytes: the page at the start
    m.type('10 print 1\\r')                  characters from the terminal, as a person may type them ahead
    m.seconds(2)                            two seconds pass
    m.screen()                              the ZX81's screen, out of its memory: 24 lines of the ZX81's codes
    m.shown()                               and what the terminal shows, made into the same
    z = Real(); z.type('10 PRINT 1\\n')      the second one, which has the true time: tools/zx81_ref.h

tools/test_zx81.py uses it. tools/zx81_bench.c is what it talks to."""
import ctypes
import json
import os
import re
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import card as cardfile                                 # noqa: E402
import places                                           # noqa: E402

B = os.path.join(places.folder('zx81'), 'build')
ROM = places.rom('zx81.bin')
SOFTWARE = os.path.join(places.folder('zx81'), 'software')
ZX81_ROM = open(os.path.join(SOFTWARE, 'ZX81.ROM'), 'rb').read()
SECOND = 7372800                                        # steps
FRAME = SECOND // 50
ZX_SECOND = 3250000                                     # the ZX81's clock periods

# The ZX81's characters $00 to $3F. The blocks are as Unicode has them
ALPHABET = ' ▘▝▀▖▌▞▛▒🮏🮎"£$:?()><=+-*/;,.0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ'
assert len(ALPHABET) == 64
CP437 = {0x20: ' ', 0xDF: '▀', 0xDC: '▄', 0xDB: '█', 0xDD: '▌', 0xB0: '░', 0xB1: '▒'}


class Wrong(Exception):
    pass


def check(ok, what):
    if not ok:
        raise Wrong(what)


def newer(what, made_of):
    return os.path.exists(what) and os.path.getmtime(what) >= max(map(os.path.getmtime, made_of))


def setup():
    """Build the bench and the ROM, if they are older than what they are made of. Gives the bench, and the ROM's names."""
    os.makedirs(B, exist_ok=True)
    steps = os.path.join(ROOT, 'build', 'steps.h')
    if not newer(steps, [os.path.join(HERE, 'steps.py'), os.path.join(ROOT, 'gal', 'steps.txt')]):
        subprocess.run([sys.executable, os.path.join(HERE, 'steps.py'), 'model'], check=True, stdout=subprocess.DEVNULL)
    sources = [os.path.join(HERE, f) for f in ('zx81_bench.c', 'zx81_ref.h', 'z80_ref.h', 'model.c')]
    bench = os.path.join(B, 'bench.so')
    if not newer(bench, sources + [steps]):
        subprocess.run(['cc', '-O2', '-w', '-shared', '-fPIC', '-o', bench, sources[0]], check=True)
    shared = os.path.join(ROOT, 'banks', 'shared')
    made_of = [ROM[:-4] + '.asm', os.path.join(os.path.dirname(ROM), 'ports.asm')] + [
        os.path.join(shared, f) for f in ('z80.asm', 'z80-start.asm', 'sd.asm', 'folders.asm', 'start.asm', 'start-disk.asm')]
    if not newer(ROM[:-4] + '.json', made_of):
        subprocess.run([sys.executable, os.path.join(HERE, 'asm.py'), ROM[:-4] + '.asm', '--set', 'SMALL', '--set', 'STDISK', '--set', 'STQUEUE', '--tight'], check=True, stdout=subprocess.DEVNULL)
    lib = ctypes.CDLL(bench)
    u64, i64, size, u8 = ctypes.c_ulonglong, ctypes.c_longlong, ctypes.c_size_t, ctypes.POINTER(ctypes.c_uint8)
    for name, gives, takes in (
            ('zb_until', i64, [ctypes.c_uint, u64]), ('zb_steps', None, [u64]), ('zb_send', None, [ctypes.c_char_p, size]),
            ('zb_ram', u8, []), ('zb_out', u8, []), ('zb_out_len', size, []), ('zb_now', u64, []), ('zb_gap', u64, []), ('zb_card', None, [ctypes.c_char_p]),
            ('zb_faults', ctypes.c_long, []), ('zb_lost', ctypes.c_long, []), ('zb_prof', ctypes.POINTER(u64), []),
            ('zb_start', None, [ctypes.c_char_p, ctypes.c_int]), ('zb_sector', ctypes.c_int, [ctypes.c_ulong, ctypes.c_char_p]),
            ('zr_start', None, [ctypes.c_char_p]), ('zr_run', None, [u64]), ('zr_until', i64, [ctypes.c_uint, u64]),
            ('zr_load', None, [ctypes.c_char_p, size]), ('zr_ram', u8, []), ('zr_now', u64, []), ('zr_pictures', ctypes.c_long, [])):
        getattr(lib, name).restype, getattr(lib, name).argtypes = gives, takes
    return lib, json.load(open(ROM[:-4] + '.json'))['symbols']


def screen_of(ram):
    """What is on the ZX81's screen: 24 rows of 32 codes, out of its memory."""
    at = ram[0x400C] | ram[0x400D] << 8
    rows = []
    at += 1
    for _ in range(24):
        row = []
        while len(row) < 33 and ram[at & 0x7FFF] != 0x76:
            row.append(ram[at & 0x7FFF]); at += 1
        at += 1
        rows.append(bytes(row[:32]).ljust(32, b'\0'))
    return rows


def text_of(rows):
    """The same to read: a character in reverse has a ~ after it, if marks is wanted"""
    return '\n'.join(''.join(ALPHABET[c & 63] for c in row).rstrip() for row in rows)


class Terminal:
    """24 lines of 80 characters, each with whether it is in reverse."""
    def __init__(self):
        self.lines, self.x, self.y, self.rest = [[(32, 0)] * 80 for _ in range(24)], 0, 0, b''
        self.reverse, self.cursor, self.tells = 0, True, 0

    def put(self, data):
        data = self.rest + data
        i = 0
        while i < len(data):
            c = data[i]
            if c == 27:
                if data[i + 1:i + 2] == b'c':           # as if it had just been switched on
                    self.__init__()
                    data, i = data[i + 2:], 0
                    continue
                if data[i + 1:i + 2] == b'F':           # Picoterm: all 256 characters
                    i += 2; continue
                m = re.compile(rb'\x1b\[([?=0-9;]*)([A-Za-z])').match(data, i)
                if not m:
                    check(len(data) - i < 12, f'the terminal does not know {data[i:i + 12]}')
                    break
                i = m.end()
                what, numbers = m[2], m[1]
                if what == b'J': self.lines = [[(32, 0)] * 80 for _ in range(24)]
                elif what == b'H':
                    at = [int(n or 1) for n in (numbers or b'1;1').split(b';')]
                    self.y, self.x = at[0] - 1, at[1] - 1
                    check(self.y < 24 and self.x < 80, f'the cursor goes to {at}')
                elif what == b'm':
                    check(numbers in (b'', b'7'), f'the terminal does not know {m[0]}')
                    self.reverse = int(numbers == b'7')
                elif numbers == b'?25': self.cursor = what == b'h'
                elif what == b'u' and numbers[:1] == b'=': self.tells = int(numbers[1:])
                else: raise Wrong(f'the terminal does not know {m[0]}')
                continue
            i += 1
            if c == 13: self.x = 0
            elif c == 10: self.y += 1
            else:
                check(c >= 32, f'control character {c}')
                check(self.x < 80 and self.y < 24, 'a character outside the screen')
                self.lines[self.y][self.x] = (c, self.reverse)
                self.x += 1
        self.rest = data[i:]

    def text(self):
        return '\n'.join(''.join(CP437.get(c, chr(c)) for c, _ in line).rstrip() for line in self.lines)


class Machine:
    def __init__(self, files=None, rom=True, seed=1, card=True, text=None):
        self.lib, self.names = setup()
        self.lib.zb_start(ROM.encode(), seed)
        if card:
            made = cardfile.Card()
            made.format()
            for name, data in {**({'ZX81.ROM': ZX81_ROM} if rom else {}), **(files or {})}.items():
                made.write(name.encode(), data, 'P')
            if text:
                for n in range(40): made.write(b'NOTE%d.TXT' % n, b'a note\r\n', 'TXT')     # (so the text is in the third sector of the directory)
                made.write(b'ZX81.TXT', text, 'TXT')
            with tempfile.NamedTemporaryFile(suffix='.img') as f:
                made.save(f.name)
                self.lib.zb_card(f.name.encode())
        else: self.lib.zb_card(None)
        self.ram, self.terminal, self.seen = self.lib.zb_ram(), Terminal(), 0

    def type(self, text):
        data = text if isinstance(text, bytes) else text.encode('latin-1')
        self.lib.zb_send(data, len(data))

    def steps(self, n):
        self.lib.zb_steps(n)
        n = self.lib.zb_out_len()
        if n > self.seen: self.terminal.put(ctypes.string_at(ctypes.addressof(self.lib.zb_out().contents) + self.seen, n - self.seen))
        self.seen = n
        check(not self.lib.zb_faults(), 'the model found something wrong')

    def seconds(self, n): self.steps(int(n * SECOND))
    def cell(self, name): return self.ram[0xFE00 + self.names[name]]
    def memory(self): return ctypes.string_at(self.lib.zb_ram(), 65536)
    def screen(self): return screen_of(self.memory())

    def shown(self):
        """The terminal's left 64 columns, made into the ZX81's codes: with the names of its own tables."""
        ram, codes = self.memory(), {}
        left, right, how = (self.names[n] for n in ('CHL', 'CHR', 'CHV'))
        for c in [*range(64), *range(128, 192)]:
            codes.setdefault((ram[left + c], ram[right + c], ram[how + c]), c)
        self.same = {c: codes[ram[left + c], ram[right + c], ram[how + c]] for c in [*range(64), *range(128, 192)]}
        return [bytes(codes.get((line[2 * x][0], line[2 * x + 1][0], line[2 * x][1]), 0x7F) for x in range(32)) for line in self.terminal.lines]

    def right(self):
        """Does the terminal show what is on the ZX81's screen?"""
        shown = self.shown()
        return shown == [bytes(self.same[c & 0xBF] for c in row) for row in self.screen()]

    def wait(self, text, seconds=20):
        for _ in range(int(seconds * 25)):
            self.steps(FRAME * 2)
            if text in text_of(self.screen()): return
        raise Wrong(f'{text!r} did not come. The screen:\n{text_of(self.screen())}')


class Real:
    """The second ZX81. Its keys: ^ is SHIFT, / NEWLINE, _ SPACE, and the others as they are."""
    def __init__(self):
        self.lib, _ = setup()
        self.lib.zr_start(ZX81_ROM)
        self.ram = self.lib.zr_ram()

    def seconds(self, n): self.lib.zr_run(int(n * ZX_SECOND))

    def press(self, *keys, frames=3):
        """Each of these one after another. '^P' is two keys at once. It waits until the ZX81 wants a key"""
        for key in keys:
            check(self.lib.zr_until(0x4CF, 60 * ZX_SECOND) >= 0, 'the second ZX81 never waits for a key')
            for c in key: self.lib.zr_key(ord(c), 1)
            self.seconds(frames / 50)
            for c in key: self.lib.zr_key(ord(c), 0)
            self.seconds(.14)

    def screen(self): return screen_of(ctypes.string_at(self.lib.zr_ram(), 65536))
