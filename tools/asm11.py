#!/usr/bin/env python3
"""A small PDP-11 assembler, for the test programs of tools/test_pdp11.py. It writes DEC's way:

    start:  mov  #1000, sp          ; a comment
            tstb @#177564           ; numbers are octal, or decimal with a dot: 10.
            bpl  .-4
            mov  table(r1), r0
            .word 1, start
            .ascii "text\\r\\n"     ; .byte and .even too, .blkw N for N words of 0, and .org ADDRESS

    python3 tools/asm11.py PROGRAM.S OUT.BIN        the program from address 0, as the words are in memory
"""
import re
import sys

TWO = {'mov': 0o010000, 'cmp': 0o020000, 'bit': 0o030000, 'bic': 0o040000, 'bis': 0o050000}
TWO.update({name + 'b': code | 0o100000 for name, code in list(TWO.items())})
TWO.update(add=0o060000, sub=0o160000)
ONE = {name: 0o005000 + n * 0o100 for n, name in enumerate(
    ['clr', 'com', 'inc', 'dec', 'neg', 'adc', 'sbc', 'tst', 'ror', 'rol', 'asr', 'asl'])}
ONE.update({name + 'b': code | 0o100000 for name, code in list(ONE.items())})
ONE.update(jmp=0o000100, swab=0o000300, sxt=0o006700)
BRANCH = dict(br=0o000400, bne=0o001000, beq=0o001400, bge=0o002000, blt=0o002400, bgt=0o003000, ble=0o003400,
              bpl=0o100000, bmi=0o100400, bhi=0o101000, blos=0o101400, bvc=0o102000, bvs=0o102400,
              bcc=0o103000, bcs=0o103400, bhis=0o103000, blo=0o103400)
NONE = dict(halt=0, wait=1, rti=2, bpt=3, iot=4, reset=5, rtt=6, nop=0o240, clc=0o241, clv=0o242, clz=0o244, cln=0o250,
            ccc=0o257, sec=0o261, sev=0o262, sez=0o264, sen=0o270, scc=0o277)
REG_SRC = dict(mul=0o070000, div=0o071000, ash=0o072000, ashc=0o073000)     # mul SRC, R
REG_DST = dict(xor=0o074000, jsr=0o004000)                                  # xor R, DST
REGISTER = {**{f'r{n}': n for n in range(8)}, 'sp': 6, 'pc': 7}


class Program:
    def __init__(self, source):
        self.names = {}
        for final in (False, True):
            self.final, self.out = final, bytearray()
            for number, line in enumerate(source.split('\n'), 1):
                try:
                    self.line(re.sub(r';(?=(?:[^"]*"[^"]*")*[^"]*$).*', '', line).strip())
                except (ValueError, KeyError, IndexError) as error:
                    raise SystemExit(f'line {number}: {line.strip()}: {error}')

    def value(self, text):
        def one(m):
            t = m[0]
            if t == '.':
                return str(self.here)
            if t[0].isdigit():
                return t[:-1] if t.endswith('.') else str(int(t, 8))
            if t not in self.names and self.final:
                raise ValueError(f'unknown name {t}')
            return str(self.names.get(t, 0))
        text = re.sub(r"'(.)", lambda m: f'{ord(m[1])}.', text.strip())
        done = re.sub(r'\d+\.?|[A-Za-z_]\w*|\.', one, text)
        if not re.fullmatch(r'[-+*\d\s]+', done):
            raise ValueError(f'cannot read {text}')
        return eval(done) & 0xFFFF

    def word(self, value):
        self.out += bytes((value & 255, value >> 8 & 255))

    def operand(self, text):
        """(the six bits, the word after the instruction or None, whether that is relative to PC)."""
        text = text.strip().lower() if "'" not in text else text.strip()
        at = 0
        if text.startswith('@'):
            at, text = 8, text[1:]
        if text in REGISTER:
            return at | REGISTER[text], None, False
        if text.startswith('#'):
            return 0o27 | at, self.value(text[1:]), False
        m = re.fullmatch(r'(-?)\((\w+)\)(\+?)', text)
        if m and m[2] in REGISTER:
            n = REGISTER[m[2]]
            if m[1]:
                return 0o40 | at | n, None, False
            if m[3]:
                return 0o20 | at | n, None, False
            return (0o70 | n, 0, False) if at else (0o10 | n, None, False)      # @(r) is @0(r)
        m = re.fullmatch(r'(.+)\((\w+)\)', text)
        if m and m[2] in REGISTER:
            return 0o60 | at | REGISTER[m[2]], self.value(m[1]), False
        return 0o67 | at, self.value(text), True

    def put(self, code, *operands):
        done = [self.operand(o) for o in operands]
        for n, (six, _, _) in enumerate(done):
            code |= six << 6 * (len(done) - 1 - n)
        self.word(code)
        for _, more, relative in done:
            if more is not None:
                self.word(more - len(self.out) - 2 if relative else more)

    def line(self, text):
        self.here = len(self.out)
        m = re.match(r'(\w+):\s*', text)
        if m:
            self.names[m[1]] = self.here
            return self.line(text[m.end():])
        m = re.match(r'(\w+)\s*=\s*(.+)', text)
        if m:
            self.names[m[1]] = self.value(m[2])
            return
        if not text:
            return
        op, _, rest = text.partition(' ')
        op, rest = op.lower(), rest.strip()
        if op == '.ascii':
            self.out += rest.strip('"').encode().decode('unicode_escape').encode('latin-1')
        elif op == '.even':
            self.out += bytes(len(self.out) & 1)
        elif op == '.blkw':
            self.out += bytes(2 * self.value(rest))
        elif op == '.org':
            self.out += bytes(self.value(rest) - len(self.out))
        elif op in ('.word', '.byte'):
            for part in rest.split(','):
                value = self.value(part)
                self.out += bytes((value & 255,)) if op == '.byte' else bytes((value & 255, value >> 8))
        elif op in NONE:
            self.word(NONE[op])
        elif op in ('emt', 'trap'):
            self.word((0o104000 if op == 'emt' else 0o104400) | (self.value(rest) if rest else 0))
        elif op == 'rts':
            self.word(0o200 | REGISTER[rest.lower()])
        elif op == 'mark':
            self.word(0o6400 | self.value(rest))
        elif op in BRANCH:
            words = (self.value(rest) - self.here - 2 + 0x8000 & 0xFFFF) - 0x8000 >> 1
            if self.final and not -128 <= words < 128:
                raise ValueError('too far for a branch')
            self.word(BRANCH[op] | words & 255)
        elif op == 'sob':
            register, to = rest.split(',')
            words = self.here + 2 - self.value(to) >> 1
            if self.final and not 0 <= words < 64:
                raise ValueError('too far for SOB')
            self.word(0o077000 | REGISTER[register.strip().lower()] << 6 | words & 63)
        elif op in ONE:
            self.put(ONE[op], rest)
        else:
            first, second = self.split(rest)
            if op in TWO:
                self.put(TWO[op], first, second)
            elif op in REG_SRC:
                self.put(REG_SRC[op] | REGISTER[second.lower()] << 6, first)
            elif op in REG_DST:
                self.put(REG_DST[op] | REGISTER[first.lower()] << 6, second)
            else:
                raise ValueError(f'no such instruction: {op}')

    @staticmethod
    def split(text):
        first, comma, second = text.partition(',')
        if not comma:
            raise ValueError('two operands are wanted')
        return first.strip(), second.strip()


def assemble(source):
    return bytes(Program(source).out)


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    open(sys.argv[2], 'wb').write(assemble(open(sys.argv[1]).read()))
