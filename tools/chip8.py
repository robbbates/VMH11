"""CHIP-8's ROM bank for tests: chip8.bin in the machine's model, with a terminal, a panel and a card.

    m = Machine(panel=True, card=bytes)     power on. panel=False: no panel. card=None: no card
    m.type('w')                             characters from the terminal
    m.wait()                                until the list is on the screen, and all of it has been sent
    m.frame()                               on to the next frame, with notes of what the game did
    m.follow(ref)                           the same, and tools/ref_chip8.py must have done the same

tools/test_chip8.py uses it. tools/chip8_bench.c is what it talks to."""
import ctypes
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import places                                           # noqa: E402

B = os.path.join(places.folder('chip8'), 'build')
ROM = places.rom('chip8.bin')
FRAME = 122880                                          # steps in 1/60 second

# The panel's key for each of its names (docs/panel.md)
PANEL = {**{f'{n:X}': n for n in range(16)}, 'N': 16, 'V': 17, '+': 18, 'G': 19, 'P': 20, 'S': 21, 'R': 22, '-': 23}
ON_KEYBOARD = 'X123QWEASDZC4RFV'                        # what to type for key 0, 1, 2 ... 15


class Wrong(Exception):
    pass


def check(ok, what):
    if not ok:
        raise Wrong(what)


class Note(ctypes.Structure):
    _fields_ = [('pc', ctypes.c_uint16), ('i', ctypes.c_uint16), ('v', ctypes.c_uint8 * 16), ('rc', ctypes.c_uint8), ('waitk', ctypes.c_uint8),
                ('steps', ctypes.c_uint32), ('counted', ctypes.c_uint32)]


def newer(what, made_of):
    return os.path.exists(what) and os.path.getmtime(what) >= max(map(os.path.getmtime, made_of))


def setup():
    """Build the bench, if it is older than what it is made of. Gives it, and the ROM's names."""
    os.makedirs(B, exist_ok=True)
    steps = os.path.join(ROOT, 'build', 'steps.h')
    if not newer(steps, [os.path.join(HERE, 'steps.py'), os.path.join(ROOT, 'gal', 'steps.txt')]):
        subprocess.run([sys.executable, os.path.join(HERE, 'steps.py'), 'model'], check=True, stdout=subprocess.DEVNULL)
    source, bench = os.path.join(HERE, 'chip8_bench.c'), os.path.join(B, 'bench.so')
    if not newer(bench, [source, os.path.join(HERE, 'model.c'), steps]):
        subprocess.run(['cc', '-O2', '-w', '-shared', '-fPIC', '-o', bench, source], check=True)
    if not newer(ROM[:-4] + '.json', [ROM[:-4] + '.asm']):
        subprocess.run([sys.executable, os.path.join(HERE, 'asm.py'), ROM[:-4] + '.asm'], check=True, stdout=subprocess.DEVNULL)
    names = json.load(open(ROM[:-4] + '.json'))
    open(os.path.join(B, 'rom.watch'), 'w').write('\n'.join(names['watch']) + '\n')
    lib = ctypes.CDLL(bench)
    for name in ('cb_until', 'cb_frame', 'cb_rested'): getattr(lib, name).restype = ctypes.c_longlong
    lib.cb_until.argtypes = [ctypes.c_uint, ctypes.c_ulonglong]
    lib.cb_frame.argtypes = [ctypes.c_ulonglong]
    lib.cb_steps.argtypes = [ctypes.c_ulonglong]
    lib.cb_now.restype = ctypes.c_ulonglong
    lib.cb_notes.restype = ctypes.POINTER(Note)
    for name in ('cb_ram', 'cb_out'): getattr(lib, name).restype = ctypes.POINTER(ctypes.c_uint8)
    lib.cb_out_len.restype = ctypes.c_size_t
    for name in ('cb_lost', 'cb_faults'): getattr(lib, name).restype = ctypes.c_long
    lib.cb_send.argtypes = [ctypes.c_char_p, ctypes.c_size_t]
    lib.cb_card.argtypes = [ctypes.c_char_p, ctypes.c_size_t, ctypes.c_int]
    lib.cb_minds.argtypes = [ctypes.c_long]
    return lib, names['symbols']


class Terminal:
    """24 lines of 80 characters, bytes and all."""
    def __init__(self):
        self.lines, self.x, self.y, self.rest = [[32] * 80 for _ in range(24)], 0, 0, b''
        self.cursor, self.all256, self.bells, self.outside = True, None, 0, 0

    def put(self, data):
        data = self.rest + data
        i = 0
        while i < len(data):
            c = data[i]
            if c == 27:
                m = re.compile(rb'\x1b(?:([FG])|\[([?0-9;]*)([A-Za-z]))').match(data, i)
                if not m:
                    break
                i = m.end()
                if m[1]: self.all256 = m[1] == b'F'
                elif m[3] == b'J': self.lines = [[32] * 80 for _ in range(24)]
                elif m[3] == b'H':
                    at = [int(n or 1) for n in (m[2] or b'1;1').split(b';')]
                    self.y, self.x = at[0] - 1, at[1] - 1
                    check(self.y < 24 and self.x < 80, f'the cursor goes to {at}')
                elif m[2] == b'?25': self.cursor = m[3] == b'h'
                else: raise Wrong(f'the terminal does not know {m[0]}')
                continue
            i += 1
            if c == 7: self.bells += 1
            elif c == 13: self.x = 0
            elif c == 10: self.y += 1
            else:
                check(c >= 32, f'control character {c}')
                check(self.x < 80 and self.y < 24, 'a character outside the screen')
                self.lines[self.y][self.x] = c
                self.x += 1
        self.rest = data[i:]

    def text(self):
        return '\n'.join(bytes(line).decode('latin-1').rstrip() for line in self.lines)


class Machine:
    def __init__(self, panel=False, card=None, seed=1):
        self.lib, self.names = setup()
        lib, n = self.lib, self.names
        lib.cb_card(card or b'', len(card or b''), card is not None)
        lib.cb_start(ROM.encode(), os.path.join(B, 'rom.watch').encode(), seed, panel)
        which = [n[k] for k in ('NEXT2', 'FRAME', 'RESTED', 'V', 'IL', 'PCL', 'TIME', 'TICK', 'RC', 'WAITK')]
        lib.cb_names((ctypes.c_uint * len(which))(*which))
        self.ram, self.terminal, self.seen, self.costs = lib.cb_ram(), Terminal(), 0, None

    # ---- what a person does
    def type(self, text):
        data = text if isinstance(text, bytes) else text.encode('latin-1')
        self.lib.cb_send(data, len(data))

    def press(self, *keys):
        """Hold these keys of the panel, and no others."""
        self.lib.cb_keys(sum(1 << PANEL[k] for k in keys))

    # ---- what there is to see
    def look(self):
        """What has been sent goes to the terminal. (It has it a moment early: the UART's own 16 characters)"""
        n, out = self.lib.cb_out_len(), self.lib.cb_out()
        self.terminal.put(bytes(out[self.seen:n]))
        self.seen = n
        return self.terminal

    def cell(self, name): return self.ram[0xFE00 + self.names[name]]

    def bytes(self, at, n): return bytes(self.ram[at:at + n])

    def rows(self):
        """The dots in SCR, as tools/ref_chip8.py has them."""
        screen = self.bytes(self.names['SCR'], 1024)
        return [int(''.join(str(screen[64 * (y // 2) + x] >> (y & 1) & 1) for x in range(64)), 2) for y in range(32)]

    def shown(self):
        """The dots on the terminal, from the characters there."""
        look = self.bytes(0xFE00 + self.names['LOOK'], 4)
        t = self.look()
        top, left = self.names['ROW0'] - 1, self.names['COL0'] - 1
        rows = []
        for y in range(32):
            cells = t.lines[top + y // 2][left:left + 64]
            check(all(c in look for c in cells), f'{bytes(cells)} in row {y} of the dots')
            rows.append(int(''.join(str(look.index(c) >> (y & 1) & 1) for c in cells), 2))
        return rows

    # ---- time goes by
    def frame(self):
        n = self.lib.cb_frame(240 * FRAME)
        check(n >= 0, 'no frame begins')
        return n

    def frames(self, n):
        for _ in range(n): self.frame()

    def follow(self, ref, keys=None):
        """A frame, and the reference does the same instructions: the same registers before each, and at the end the same
        memory and dots. Gives (steps of the frame, how many instructions, steps that were left over)."""
        lib, n = self.lib, self.names
        ref.tick()                                      # (the ROM's frame: first the timers and the keys, then the instructions)
        steps = self.frame()
        ref.keys = 0
        for cell, at in ('PK0', 0), ('PK1', 6), ('PK2', 12):        # which keys the game saw, and it is these that the reference gets
            bits = self.cell(cell)
            ref.keys |= (bits & 7 | bits >> 1 & 0x38) << at & 0xFFFF
        if keys is not None: check(ref.keys == keys, f'the game sees keys {ref.keys:04X}, and {keys:04X} are down')
        notes, count = lib.cb_notes(), lib.cb_n_notes()
        for k in range(count):
            a = notes[k]
            b = notes[k + 1] if k + 1 < count else None
            check((a.pc + 1 & 0xFFFF, a.i, list(a.v)) == (ref.pc, ref.i, ref.v),
                  f'before instruction {k} of the frame: PC {a.pc + 1:03X} I {a.i:03X} V {bytes(a.v).hex()}, and it should be {ref.pc:03X} {ref.i:03X} {bytes(ref.v).hex()}')
            self.rc = b.rc if b else self.cell('RC')
            if b and self.costs is not None:            # what it took, and what the ROM thinks that it took
                op, nn = ref.m[ref.pc] >> 4, ref.m[ref.pc + 1]
                kind = f'{op:X}' + (f'{nn & 15:X}' if op == 8 else f'{nn:02X}' if op in (0, 14, 15) else '')
                rows = [ref.m[ref.i + k] for k in range(nn & 15)] if op == 13 else ref.m[ref.pc] & 15
                self.costs.append((kind, b.steps - a.steps, b.counted - a.counted, rows))
            ref.random = lambda: self.rc
            ref.step()
        check(self.bytes(0, 4352) == bytes(ref.m), 'the memory is not the same')
        check(self.rows() == ref.rows, 'the dots are not the same')
        check((self.cell('DT'), self.cell('ST')) == (ref.dt, ref.st), 'the timers are not the same')
        return steps, count, lib.cb_rested()

    def quiet(self):
        """Until nothing is waiting to be sent."""
        for _ in range(400):
            self.frame()
            if self.cell('HEAD') == self.cell('TAIL') and self.lib.cb_quiet():
                if self.cell('MODE') or not any(c & 12 for c in self.bytes(self.names['SCR'], 1024)): return
        raise Wrong('it never stops sending')

    def start(self):
        """From power on to the list."""
        check(self.lib.cb_until(self.names['LISTED'], 3 * 7372800) >= 0, 'the list does not come')
        self.quiet()

    def done(self):
        check(self.lib.cb_faults() == 0, f'{self.lib.cb_faults()} faults: see above')
        check(self.lib.cb_lost() == 0, f'{self.lib.cb_lost()} characters were lost')


# ---- the games
def lines(text=None):
    """CHIP8.TXT: {file: (instructions in a frame, quirks, title, author, keys)}."""
    text = open(os.path.join(places.CHIP8, 'CHIP8.TXT')).read() if text is None else text
    out = {}
    for line in text.splitlines():
        if line and line[0] != ';':
            file, speed, quirks, title, author, keys = line.split('|')
            out[file] = int(speed), quirks.replace('-', ''), title, author, keys
    return out


def game(file):
    return open(os.path.join(places.CHIP8, file), 'rb').read()


def card(files):
    """A card's image with these files on it, {name: bytes}."""
    import tempfile
    with tempfile.TemporaryDirectory() as folder:
        for name, data in files.items(): open(os.path.join(folder, name), 'wb').write(data)
        image = os.path.join(folder, '..', os.path.basename(folder) + '.img')
        subprocess.run([sys.executable, os.path.join(HERE, 'card.py'), 'make', image, folder], check=True, stdout=subprocess.DEVNULL)
        data = open(image, 'rb').read()
        os.remove(image)
        return data
