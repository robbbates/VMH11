"""A second CHIP-8, to hold the ROM's against: plain, and written apart from it. tools/test_chip8.py uses it.

It does what Octo does, the assembler and emulator that the CHIP-8 Archive's games were tried with, for its "options"
say how Octo has to be set. What different interpreters did differently is in quirks, a set of letters:

    S   8XY6 and 8XYE shift VX, and do not take VY        Octo: shiftQuirks
    I   FX55 and FX65 leave I alone                       loadStoreQuirks
    J   BNNN adds VX, X being the first digit of NNN      jumpQuirks
    C   a sprite is cut off at the edge, and does not go on at the other side     clipQuirks
    V   after a DRW no more is done in this 1/60 second   vBlankQuirks
    L   8XY1, 8XY2 and 8XY3 set VF to 0                   logicQuirks
"""
FONT = bytes.fromhex('F0909090F0 2060202070 F010F080F0 F010F010F0 9090F01010 F080F010F0 F080F090F0 F010204040 F090F090F0 F090F010F0'
                     'F090F09090 E090E090E0 F0808080F0 E0909090E0 F080F080F0 F080F08080')


class Stop(Exception):
    """An instruction that a CHIP-8 does not have."""


class Chip8:
    def __init__(self, program, quirks='', random=None):
        self.m = bytearray(4096 + 256)                  # (a page more, for a pointer that runs over the end)
        self.m[:80] = FONT
        self.m[512:512 + len(program)] = program
        self.v, self.i, self.pc, self.stack = [0] * 16, 0, 512, []
        self.dt = self.st = 0
        self.rows = [0] * 32                            # the dots: a number of 64 bits for each row, the leftmost dot the highest
        self.quirks = quirks
        self.random = random or (lambda: 0)
        self.keys = 0                                   # bit k: key k is down
        self.waits = None                               # FX0A: None, or 'down' until a key goes down, or that key, until it is let go
        self.count = {}                                 # how often each kind of instruction was done, if somebody wants to know
        self.drawn = False

    def step(self):
        """One instruction. False: it waits, and the time goes by."""
        m, v = self.m, self.v
        a, b = m[self.pc], m[self.pc + 1]
        x, y, n, nnn = a & 15, b >> 4, b & 15, (a & 15) << 8 | b
        op = a >> 4
        self.drawn = False
        if op == 15 and b == 0x0A:
            if self.waits is None: self.waits = 'down'
            if self.waits == 'down':
                if self.keys: self.waits = (self.keys & -self.keys).bit_length() - 1
                return False
            if self.keys >> self.waits & 1: return False
            v[x], self.waits = self.waits, None
            self.pc += 2
            return True
        self.pc += 2
        if op == 0 and nnn == 0x0E0: self.rows = [0] * 32
        elif op == 0 and nnn == 0x0EE:
            if not self.stack: raise Stop('RET')
            self.pc = self.stack.pop()
        elif op == 1: self.pc = nnn
        elif op == 2: self.stack.append(self.pc); self.pc = nnn
        elif op == 3: self.pc += 2 * (v[x] == b)
        elif op == 4: self.pc += 2 * (v[x] != b)
        elif op == 5 and n == 0: self.pc += 2 * (v[x] == v[y])
        elif op == 6: v[x] = b
        elif op == 7: v[x] = v[x] + b & 255
        elif op == 8 and (n < 8 or n == 14): self.sums(x, y, n)
        elif op == 9 and n == 0: self.pc += 2 * (v[x] != v[y])
        elif op == 10: self.i = nnn
        elif op == 11: self.pc = nnn + v[x if 'J' in self.quirks else 0]
        elif op == 12: v[x] = self.random() & b
        elif op == 13: self.draw(v[x], v[y], n)
        elif op == 14 and b == 0x9E: self.pc += 2 * (self.keys >> (v[x] & 15) & 1)
        elif op == 14 and b == 0xA1: self.pc += 2 * (not self.keys >> (v[x] & 15) & 1)
        elif op == 15 and b == 0x07: v[x] = self.dt
        elif op == 15 and b == 0x15: self.dt = v[x]
        elif op == 15 and b == 0x18: self.st = v[x]
        elif op == 15 and b == 0x1E: self.i = self.i + v[x] & 0xFFF
        elif op == 15 and b == 0x29: self.i = (v[x] & 15) * 5
        elif op == 15 and b == 0x33: m[self.i:self.i + 3] = bytes((v[x] // 100, v[x] // 10 % 10, v[x] % 10))
        elif op == 15 and b == 0x55: m[self.i:self.i + x + 1] = bytes(v[:x + 1]); self.past(x)
        elif op == 15 and b == 0x65: v[:x + 1] = m[self.i:self.i + x + 1]; self.past(x)
        else: raise Stop(f'{a:02X}{b:02X} at {self.pc - 2:03X}')
        return True

    def past(self, x):
        if 'I' not in self.quirks: self.i = self.i + x + 1 & 0xFFF

    def sums(self, x, y, n):
        """8XYN. The flag goes into VF last, after the answer: so it is the flag that stays if X is F."""
        v = self.v
        p, q = v[x], v[y]
        if n in (6, 14) and 'S' in self.quirks: q = p
        r, flag = {0: (q, None), 1: (p | q, 0), 2: (p & q, 0), 3: (p ^ q, 0), 4: (p + q, p + q > 255), 5: (p - q, p >= q),
                   6: (q >> 1, q & 1), 7: (q - p, q >= p), 14: (q << 1, q >> 7)}[n]
        v[x] = r & 255
        if flag is not None and (n > 3 or 'L' in self.quirks): v[15] = int(flag)

    def draw(self, x, y, n):
        self.drawn = True
        x, y, hit = x & 63, y & 31, 0
        for k in range(n):
            if y + k > 31 and 'C' in self.quirks: break
            line = self.m[self.i + k] << 56             # its eight dots at the left edge of 64,
            line = line >> x if 'C' in self.quirks else (line >> x | line << 64 - x) & (1 << 64) - 1    # and moved right
            row = y + k & 31
            hit |= self.rows[row] & line
            self.rows[row] ^= line
        self.v[15] = int(hit != 0)

    def frame(self, n):
        """1/60 second with n instructions in it. Gives how many it did."""
        done = 0
        while done < n:
            if not self.step(): break
            done += 1
            if self.drawn and 'V' in self.quirks: break
        self.tick()
        return done

    def tick(self):
        self.dt -= self.dt > 0
        self.st -= self.st > 0

    def picture(self):
        return '\n'.join(format(row, '064b').replace('0', '.').replace('1', '#') for row in self.rows)
