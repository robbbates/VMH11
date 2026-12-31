#!/usr/bin/env python3
"""Watch the Lisp ROM at work, one DISP at a time.

    python3 tools/lisp_trace.py '(+ 1 (car x))'             # each step of the evaluator, and the core's instructions
    python3 tools/lisp_trace.py --from 2 '(define x 5)' 'x'  # typed one after the other: trace only from the 2nd
    python3 tools/lisp_trace.py --eval '(fact 5)'            # only the evaluator
    python3 tools/lisp_trace.py --quiet '(fact 5)'           # no trace: what it prints, and the steps

This is a second model of the machine, in Python, written from docs/instruction-set.md. It is
slow, a million steps in a few seconds, and it is for looking, not for testing: tools/model.c
runs the tests. Each line of the trace is one of two things:

    a place of the evaluator in lisp.asm that DISP goes to, how many bytes the two stacks hold, and E, X and V.
    an instruction of the core: where it is, the instruction as lisp-core.asm writes it, and then the registers it
    names and V, as they are before it is done.

A value is shown as Lisp would print it, cut short.
"""
import argparse
import json
import os
import re
import sys

import places
import steps

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')


# each code: how gal/steps.txt writes its instruction, and its F, which is a function or a condition
CODES = [(c[0].written, c[1]) if c else (None, None) for c in steps.by_code()]


class Machine:
    def __init__(self, rom='lisp'):
        self.rom = open(places.rom(rom + '.bin'), 'rb').read().ljust(16384, b'\xff')
        self.sym = json.load(open(places.rom(rom + '.json')))['symbols']
        self.ram = bytearray(os.urandom(65536))             # RAM wakes up as junk
        self.pc = self.mar = self.a = self.cy = 0
        self.steps = 0
        self.keys = bytearray()
        self.out = bytearray()

    # ---- the UART: only what the ROM uses
    def read(self, address):
        if 0xFEF8 <= address <= 0xFEFF:
            reg = address & 7
            if reg == 5:
                return 0x20 | (1 if self.keys else 0)
            if reg == 0 and self.keys:
                return self.keys.pop(0)
            return 0
        return self.ram[address]

    def write(self, address, value):
        if 0xFEF8 <= address <= 0xFEFF:
            if address & 7 == 0 and not self.ram[0xFEFB] & 0x80:
                self.out.append(value)
            self.ram[address] = value
            return
        self.ram[address] = value

    def fetch(self):
        byte = self.rom[self.pc]
        self.pc = self.pc + 1 & 0x3FFF
        return byte

    def alu(self, f, b, shift=False):
        a, cy = self.a, self.cy
        if f == 0:
            if shift:
                a, cy = cy << 7 | a >> 1, a & 1
            else:
                a = b
        elif f == 1:
            a &= b
        elif f == 2:
            a |= b
        elif f == 3:
            a ^= b
        elif f in (4, 5):
            total = a + b + (cy if f == 5 else 0)
            a, cy = total & 255, total >> 8
        else:
            total = a - b - (cy if f == 7 else 0)
            a, cy = total & 255, 1 if total < 0 else 0
        self.a, self.cy = a, cy

    def holds(self, c):
        a, cy = self.a, self.cy
        return (True, cy or a == 0, a == 0, a != 0, cy == 1, cy == 0, a >= 128, a < 128)[c]

    def follow(self):
        """LMP: the byte at MAR is the page, and A the low half. Its second step"""
        self.high(self.read(self.mar))
        self.low(self.a)
        self.steps += 1

    def take(self):
        """LDA M+, as the last step of another instruction"""
        self.a = self.read(self.mar)
        self.on()
        self.steps += 1

    def opS(self, f):
        """The byte at MAR and A are worked on, and the answer goes to both. INC and DEC stand where LDAS and ANDS would."""
        byte = self.read(self.mar)
        if f < 2:
            self.a = byte + (1, -1)[f] & 255
        else:
            self.alu(f, byte)
        self.write(self.mar, self.a)

    def on(self):
        self.mar = self.mar + 1 & 0xFFFF

    def low(self, byte):
        self.mar = self.mar & 0xFF00 | byte

    def high(self, byte):
        self.mar = self.mar & 0x00FF | byte << 8

    def cell(self, number):
        self.mar = 0xFE00 | number

    def disp(self, c):
        """The byte at MAR is both halves of a jump: its low five bits the page, and all of it the low half."""
        byte = self.read(self.mar)
        if self.holds(c):
            self.pc = (byte & 31) << 8 | byte
        self.on()
        self.steps += 1

    def goes(self):
        """If the next instruction is a DISP or an LMPD, and it will jump: the address of the byte that it jumps by. If not, None."""
        op = self.rom[self.pc]
        name, f = CODES[op]
        if name == 'DISP' and self.holds(f):
            return self.mar
        if name in ('LMPD', 'LMPD JNZ', 'LMPD JNC') and self.holds(f):
            return self.ram[self.mar] << 8 | self.a
        if name == 'NXD i':                                 # (over the end of a page it does not jump)
            low = self.ram[0xFE08 | op & 7] + 1 & 255
            return self.ram[0xFE09 + (op & 7)] << 8 | low if low else None
        return None

    def step(self):
        """One instruction of the real machine, by its name in gal/steps.txt."""
        op = self.fetch()
        name, f = CODES[op]
        self.steps += 2
        what, _, on_what = (name or '').partition(' ')
        if on_what in ('r', 'v', 'i', 'v,#n', 'r,#p'):      # the register's number is in the code. NXA and NXD have only 8 to 15
            self.cell(8 | op & 7 if what in ('NXA', 'NXD') else op & 15)
        elif 'cell' in on_what or name in ('CALL X', 'RET X'):      # and a cell's is the next byte
            self.cell(self.fetch())
            self.steps += name != 'LDM cell'

        if name == 'op A':                                  # LDA A is SHR A
            self.alu(f, self.a, shift=True)
        elif name == 'op #n':
            self.alu(f, self.fetch())
        elif name == 'op cell':
            self.alu(f, self.read(self.mar))
        elif name in ('op M+', 'LDA r', 'XOR v'):
            self.alu(f, self.read(self.mar))
            self.on()
        elif what in ('opS', 'INC', 'ADDS', 'ADCS'):
            self.opS(f)
            self.on()
            self.steps += 1
        elif what == 'DEC':
            self.opS(1)
            self.low(self.a)
            self.steps += 1
        elif what == 'POP':
            self.opS(1)
            self.low(self.a)
            self.a = self.read(self.mar)
            self.steps += 2
        elif name in ('STA M+', 'STA r'):
            self.write(self.mar, self.a)
            self.on()
        elif name == 'STA cell':
            self.write(self.mar, self.a)
        elif name in ('STA (i)', 'STA (cell)'):
            if name == 'STA (i)':
                self.cell(op & 15)
            self.low(self.read(self.mar))
            self.write(self.mar, self.a)
            self.steps += 1
        elif name in ('STI #n', 'STC v,#n', 'STC cell,#n', 'STC cell,#a,#b'):
            for i in range(2 if name.endswith('#b') else 1):
                self.write(self.mar, self.fetch())
                self.on()
                self.steps += i
        elif name == 'block':                               # bytes up to and with a 0
            self.steps -= 1
            byte = 1
            while byte:
                byte = self.fetch()
                self.write(self.mar, byte)
                self.on()
                self.steps += 1
        elif name == 'Jcc label':
            to = self.fetch() << 8 | self.fetch()
            if self.holds(f):
                self.pc = to & 0x3FFF
            self.steps += 1
        elif name == 'Jcc label (short)':
            to = (self.pc & 0x3F00) | self.fetch()
            if self.holds(f):
                self.pc = to
        elif name == 'DISP':
            self.disp(f)
            self.steps -= 1                                 # (disp counts its own step)
        elif what == 'LML':
            self.low(self.a if on_what.startswith('A') else self.fetch() if on_what.startswith('#n') else self.read(self.mar))
            if on_what.endswith('#p'):
                self.high(self.fetch())
                self.steps += 1
        elif what == 'LMH':
            self.high(self.a if on_what == 'A' else self.fetch() if on_what == '#n' else self.read(self.mar))
        elif name in ('LDM cell', 'INM'):
            if name == 'INM':
                self.on()
        elif what in ('LMP', 'LMPA', 'LMPD'):
            self.follow()
            if what == 'LMPA':
                self.take()
            elif what == 'LMPD':
                self.disp(f)
        elif what in ('NXA', 'NXD'):
            self.opS(0)
            self.on()
            self.steps += 1
            if self.a:
                self.follow()                               # (this counts one step of LMP's two, for the other is in its FETCH there)
                self.steps += 1
                if what == 'NXA':
                    self.take()
                else:
                    self.disp(0)
            else:                                           # over the end of a page: the high half counts too
                self.opS(0)
                self.mar = self.a << 8
                self.steps += 2
                self.take()
        elif name == 'CALL X':
            for _ in range(2):
                self.write(self.mar, self.fetch())
                self.on()
            self.pc = self.fetch() << 8 | self.fetch()
            self.steps += 3
        elif name == 'RET X':
            self.pc = (self.read(self.mar) & 0x3F) << 8 | self.read(self.mar + 1)
            self.mar += 2
            self.steps += 1
        else:
            raise SystemExit(f'${op:02X} at ${self.pc - 1:04X} is no instruction')

    # ---- looking at Lisp's memory
    def word(self, address):
        return self.ram[address] | self.ram[address + 1 << 0 & 0xFFFF] << 8

    def reg(self, name):
        return self.word(0xFE00 | self.sym[name])

    def name_of(self, symbol):
        at, cell = self.sym['NAMES'] + 3, self.sym['SYMS']      # (three empty names stand before nil's)
        while cell != symbol:
            if cell >= self.word(0xFE00 | self.sym['SYMEND']):
                return f'<symbol ${symbol:04X}>'
            at += self.ram[at] + 1
            cell += 4
        return self.ram[at + 1:at + 1 + self.ram[at]].decode('latin-1')

    def show(self, value, depth=0, room=40):
        s = self.sym
        if value >> 8 == 0xFF:
            return '<mark>' if value == 0xFF00 else '<none>'
        if s['SYMS'] <= value < s['NAMES'] and value % 4 == 0:
            return self.name_of(value)
        if value >> 8 == s['SMALL'] >> 8 and value % 4 == 0:
            return str((value & 255) // 4)
        if not s['HEAP'] <= value < s['HEAPEND'] or value % 4:
            return f'${value:04X}'
        first = self.ram[value]
        if first & 2:
            if first & 0x0E == 2:
                n = self.word(value + 2)
                return str(n - 65536 if n >= 32768 else n)
            inside = self.word(value + 2)
            body = self.show(self.word(self.word(inside + 2) + 2), depth + 1, room)         # the inside: (parameters variables . body)
            return ('(closure ' if first & 0x0E == 6 else '(macro ') + self.show(self.word(inside), depth + 1, room) + ' ' + body[1:]
        if depth > 6:
            return '...'
        parts = []
        while s['HEAP'] <= value < s['HEAPEND'] and not self.ram[value] & 2:
            parts.append(self.show(self.word(value) & ~1, depth + 1, room))
            value = self.word(value + 2) & ~1
            if sum(map(len, parts)) > room:
                parts.append('...')
                value = s['NIL']
                break
        if value != s['NIL']:
            parts += ['.', self.show(value, depth + 1, room)]
        return '(' + ' '.join(parts) + ')'


def instructions(m):
    """{a handler's place byte: (its name, how many bytes follow, what they are)} from the macros of lisp-core.asm."""
    table, name, lines = {m.sym['I_CAME'] & 255: ('came', [])}, None, []         # (DO's last byte: where BACK comes to)
    for line in open(places.rom('lisp-core.asm')):
        words = line.split(';')[0].split()
        if words[:1] == ['MACRO']:
            name, lines = words[1], []
        elif words[:1] == ['ENDM']:
            handler = lines[0][1][2:]
            lines = [line for line in lines if line[1] != '#@I_CAME']       # (DO's last byte: BACK comes to that)
            kinds = []
            for _, operand in lines[1:]:
                kinds.append('place' if operand.endswith('-1-PG') else 'far' if operand.startswith('#<') and len(lines) == 3 and name in ('GOFAR', 'DO')
                             else 'farhi' if operand.startswith('#>') else 'msg' if operand.startswith('#<') else 'byte')
            table[m.sym[handler] & 255] = (name, kinds)
            name = None
        elif name and words:
            lines.append((words[0], words[1]))
    return table


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('typed', nargs='*')
    ap.add_argument('--rom', default='lisp')
    ap.add_argument('--from', dest='first', type=int, default=1, help='trace from this line that is typed, counted from 1')
    ap.add_argument('--eval', action='store_true')
    ap.add_argument('--quiet', action='store_true')
    ap.add_argument('--max', type=int, default=200_000_000)
    ap.add_argument('--boot', action='store_true', help='trace power-on too')
    args = ap.parse_args()
    m = Machine(args.rom)
    table = instructions(m)
    s = m.sym
    registers = {s[n]: n for n in ('E', 'ENV', 'V', 'X', 'Y', 'Z', 'W', 'KNIL', 'KT', 'KMARK', 'KQUOTE', 'KDOT')}
    cells = {s[k]: k for k in ('QF', 'MODE', 'DEPTH', 'PROMPT', 'IND')}
    named = re.findall(r'^(\w+)\s*= HERE', open(places.rom('lisp-core.asm')).read(), re.M)
    core = {s[k]: k for k in named if k != 'PG'}
    spots = {v & 255: k for k, v in s.items() if v < 0x2000 and v >> 8 == v & 31 and k not in cells.values() and not k.startswith(('M_', 'R_')) and v >= 0x20}
    lines = [line.encode() + b'\r' for line in args.typed]
    typed, tracing = 0, args.boot
    while m.steps < args.max:
        if m.pc == s['KEY'] and not m.keys:         # it waits for a key: the next line is typed, or that was all
            if typed == len(lines):
                break
            m.keys += lines[typed]
            typed += 1
            tracing = not args.quiet and typed >= args.first
        ip = m.goes() if tracing else None          # DISP, and it will jump: this is where an instruction of the core is
        if ip is not None:
            code = m.ram[ip]
            if not s['CORE'] <= ip < s['BACKS']:
                deep = m.reg('SPL') - s['STACK']
                print(f'     {spots.get(code, hex(code)):<9} {m.ram[0xFE00 | s["HP"]] - s["WAIT1"]:2} {deep:5}   E={m.show(m.reg("E"))}  X={m.show(m.reg("X"))}  V={m.show(m.reg("V"))}')
                m.step()
                continue
            if args.eval:
                m.step()
                continue
            name, kinds = table.get(code, (f'?{code:02X}', []))
            operands, shown, at = [], [], ip + 1
            for kind in kinds:
                byte = m.ram[at]
                if kind == 'byte':
                    if byte in registers and name not in ('SAY', 'DEEPER', 'IFCH') and not (name in ('SETB', 'FUNC') and operands):
                        operands.append(registers[byte])
                        shown.append(f'{registers[byte]}={m.show(m.word(0xFE00 | byte))}')
                    elif byte in cells and name in ('SETB', 'ADDB') and not operands:
                        operands.append(cells[byte])
                    else:
                        operands.append(repr(chr(byte)) if name in ('SAY', 'IFCH') and 32 < byte < 127 else str(byte if byte < 128 or name != 'DEEPER' else byte - 256))
                elif kind == 'place':
                    target = (ip & 0xFF00 | byte) + 1
                    operands.append(core.get(target, f'${target:04X}'))
                elif kind == 'far':
                    target = (m.ram[at] | m.ram[at + 1] << 8) + 1
                    operands.append(core.get(target, f'${target:04X}'))
                elif kind == 'msg':
                    operands.append(next((k for k, v in s.items() if k.startswith('M_') and v & 255 == byte and v >> 8 == s['MSGS'] >> 8), str(byte)))
                at += 1
            if 'V=' not in ' '.join(shown) and name not in ('GO', 'DO', 'GOFAR'):
                shown.append(f'V={m.show(m.reg("V"))}')
            if name == 'IFCH':
                shown = [f'CH={m.ram[0xFE00 | s["CH"]]}']
            label = core.get(ip, '')
            print(f'{ip:04X} {label:<9}{name:<8} {",".join(operands):<16} {"  ".join(shown)}')
        m.step()
    text = m.out.decode('latin-1').replace('\r', '')
    print(text if args.quiet else '\n--- what was printed ---\n' + text)
    print(f'[{m.steps:,} steps]')


if __name__ == '__main__':
    main()
