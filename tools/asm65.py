#!/usr/bin/env python3
"""A small assembler for the 6502 and WDC's 65C02, in plain Python: for the 6502 programs in banks/computers/apple1/software/, for B8Script's own
source, and for the test programs that are fetched. (The VMH11's own assembler is tools/asm.py.)

    python3 tools/asm65.py SOURCE [-o OUT.bin] [-l OUT.lst] [-D NAME=VALUE ...] [--a1 START]

It reads what asm80 reads, as far as those sources use it:

  labels      NAME: anywhere, or NAME in the first column. @name belongs to the last full label above it
  numbers     $1F 1Fh %101 31 'c'       $ alone (or *) is the address of the line
  sums        + - * / & | ^ << >> ( )  = != < >    <x is the low byte of x and >x the high byte
  lines       NAME EQU x   ORG x   DB x,'text',...   DW x,...   DS n[,fill]   IF x / ELSE / ENDIF   .ERROR text
  macros      .macro NAME ... .endm, or NAME macro ... endm. A macro takes no arguments

An address below $100 that is known at the line takes the short form of an instruction. Capitals do not
matter in instructions and directives, and do in names. -D sets a name, whatever an EQU in the source says.
--a1 puts the four bytes of an Apple 1 file in front: the address of the first byte, and START, a name or a
number."""
import re, sys

MODES = 'imp acc imm zp zpx zpy izx izy abs abx aby rel ind izp iax zpr'.split()
OPS = {}
def _ops(name, **codes):
    OPS[name] = codes
for _i, _n in enumerate('ORA AND EOR ADC STA LDA CMP SBC'.split()):
    _b = _i << 5
    _ops(_n, izx=_b + 1, zp=_b + 5, imm=_b + 9, abs=_b + 13, izy=_b + 17, zpx=_b + 21, aby=_b + 25, abx=_b + 29, izp=_b + 18)
del OPS['STA']['imm']
for _i, _n in enumerate('ASL ROL LSR ROR'.split()):
    _b = _i << 5
    _ops(_n, zp=_b + 6, acc=_b + 10, abs=_b + 14, zpx=_b + 22, abx=_b + 30)
_ops('INC', acc=0x1A, zp=0xE6, abs=0xEE, zpx=0xF6, abx=0xFE); _ops('DEC', acc=0x3A, zp=0xC6, abs=0xCE, zpx=0xD6, abx=0xDE)
_ops('LDX', imm=0xA2, zp=0xA6, abs=0xAE, zpy=0xB6, aby=0xBE); _ops('LDY', imm=0xA0, zp=0xA4, abs=0xAC, zpx=0xB4, abx=0xBC)
_ops('STX', zp=0x86, abs=0x8E, zpy=0x96); _ops('STY', zp=0x84, abs=0x8C, zpx=0x94)
_ops('CPX', imm=0xE0, zp=0xE4, abs=0xEC); _ops('CPY', imm=0xC0, zp=0xC4, abs=0xCC); _ops('BIT', zp=0x24, abs=0x2C, imm=0x89, zpx=0x34, abx=0x3C)
_ops('JMP', abs=0x4C, ind=0x6C, iax=0x7C); _ops('JSR', abs=0x20)
for _n, _c in dict(BPL=0x10, BMI=0x30, BVC=0x50, BVS=0x70, BCC=0x90, BCS=0xB0, BNE=0xD0, BEQ=0xF0, BRA=0x80).items():
    _ops(_n, rel=_c)
for _n, _c in dict(BRK=0, PHP=8, CLC=0x18, PLP=0x28, SEC=0x38, RTI=0x40, PHA=0x48, CLI=0x58, RTS=0x60, PLA=0x68, SEI=0x78, DEY=0x88, TXA=0x8A,
                   TYA=0x98, TXS=0x9A, TAY=0xA8, TAX=0xAA, CLV=0xB8, TSX=0xBA, INY=0xC8, DEX=0xCA, CLD=0xD8, INX=0xE8, NOP=0xEA, SED=0xF8, PHX=0xDA, PHY=0x5A, PLX=0xFA, PLY=0x7A).items():
    _ops(_n, imp=_c)
_ops('STZ', zp=0x64, zpx=0x74, abs=0x9C, abx=0x9E); _ops('TSB', zp=0x04, abs=0x0C); _ops('TRB', zp=0x14, abs=0x1C)
for _i in range(8):
    _ops(f'RMB{_i}', zp=_i * 16 + 0x07); _ops(f'SMB{_i}', zp=_i * 16 + 0x87)
    _ops(f'BBR{_i}', zpr=_i * 16 + 0x0F); _ops(f'BBS{_i}', zpr=_i * 16 + 0x8F)

TOKEN = re.compile(r"""\s*(?:(?P<char>'(?:[^'])')|(?P<hexh>[0-9][0-9A-Fa-f]*[hH]\b)|(?P<hex>\$[0-9A-Fa-f]+)|(?P<bin>%[01]+)|(?P<dec>[0-9]+)
    |(?P<name>[@A-Za-z_][A-Za-z_0-9.@]*)|(?P<op><<|>>|!=|[-+*/&|^()=<>$]))""", re.X)

class Unknown(Exception):
    pass


class Assembler:
    def __init__(self, text, defines=None):
        self.lines = text.split('\n')
        self.defines = dict(defines or {})
        self.names = {}
        self.errors = []

    def value(self, text):
        """What a sum comes to. A name that is not known yet raises Unknown."""
        out, at, value_next = [], 0, True
        text = text.strip()
        low = None
        if text[:1] in '<>' and text[:2] not in ('<<', '>>'):
            low, text = text[0], text[1:]
        while at < len(text):
            m = TOKEN.match(text, at)
            if not m:
                raise ValueError(f'cannot read {text!r}')
            at = m.end()
            kind, t = m.lastgroup, m.group(m.lastgroup)
            if kind == 'op':
                if t == '$' or (t == '*' and value_next):
                    out.append(str(self.pc)); value_next = False
                else:
                    out.append({'=': '==', '/': '//'}.get(t, t))
                    value_next = t != ')'
                continue
            value_next = False
            if kind == 'char': out.append(str(ord(t[1])))
            elif kind == 'hexh': out.append(str(int(t[:-1], 16)))
            elif kind == 'hex': out.append(str(int(t[1:], 16)))
            elif kind == 'bin': out.append(str(int(t[1:], 2)))
            elif kind == 'dec': out.append(str(int(t)))
            else:
                t = self.scope + t if t[0] == '@' else t
                if t not in self.seen and t not in self.names:
                    raise Unknown(t)
                out.append(str(self.seen.get(t, self.names.get(t))))
        v = int(eval(' '.join(f'({x})' if x[0] == '-' and len(x) > 1 else x for x in out), {'__builtins__': {}}))
        return v & 255 if low == '<' else v >> 8 & 255 if low == '>' else v

    def number(self, text):
        """The same, but 0 for a name that is not known yet: the next time round it is."""
        try:
            return self.value(text)
        except Unknown as e:
            self.unknown.add(str(e))
            return 0

    @staticmethod
    def split(text):
        """The parts between the commas, leaving alone those in quotes and in brackets."""
        parts, now, quote, deep = [], '', '', 0
        for c in text:
            if quote:
                quote = '' if c == quote else quote
            elif c in '\'"': quote = c
            elif c in '()': deep += 1 if c == '(' else -1
            elif c == ',' and not deep:
                parts.append(now.strip()); now = ''
                continue
            now += c
        return parts + [now.strip()] if now.strip() or parts else []

    @staticmethod
    def bare(line):
        """The line without its comment."""
        quote = ''
        for i, c in enumerate(line):
            if quote: quote = '' if c == quote else quote
            elif c in '\'"': quote = c
            elif c == ';': return line[:i].rstrip()
        return line.rstrip()

    def emit(self, *bytes_):
        for b in bytes_:
            if self.pc > 0xFFFF:
                raise ValueError('past $FFFF')
            self.mem[self.pc] = b & 255
            self.pc += 1

    def label(self, name, v):
        if name[0] == '@': name = self.scope + name
        elif self.is_label: self.scope = name
        if name in self.seen and self.seen[name] != v:
            raise ValueError(f'{name} is there twice')
        self.seen[name] = v

    def one_pass(self):
        self.pc, self.mem, self.seen, self.scope = 0, {}, dict(self.defines), ''
        self.listing, self.unknown = [], set()
        self.late = []              # what is only an error if it is still there when the addresses have settled
        self.macros, self.making, self.ifs = {}, None, []
        for n, line in enumerate(self.lines, 1):
            self.do_line(n, line, 0)
        if self.ifs: raise SystemExit('an IF without its ENDIF')

    def do_line(self, n, line, deep):
        start, text = self.pc, self.bare(line)
        self.line = n
        self.is_label = True
        try:
            self.do_text(text, n, deep)
        except (ValueError, SyntaxError, ZeroDivisionError) as e:
            raise SystemExit(f'line {n}: {line.strip()}\n  {e}')
        self.listing.append((start, [self.mem.get(x, 0) for x in range(start, self.pc)] if self.pc - start < 4096 else [], line))

    def do_text(self, text, n, deep):
        words = text.split(None, 2)
        up = [w.upper() for w in words[:2]] + ['', '']
        if self.making is not None:
            if up[0] in ('.ENDM', 'ENDM'): self.making = None
            else: self.macros[self.making].append(text)
            return
        first = up[0].lstrip('.')
        if first == 'IF':
            on = all(self.ifs)
            v = self.number(text.split(None, 1)[1]) if on else 0
            self.ifs.append(on and v != 0)
            return
        if first == 'ELSE':
            self.ifs[-1] = all(self.ifs[:-1]) and not self.ifs[-1]
            return
        if first == 'ENDIF':
            self.ifs.pop()
            return
        if not all(self.ifs) or not words:
            return
        if first == 'MACRO': self.making = words[1]; self.macros[words[1]] = []; return
        if up[1].lstrip('.') == 'MACRO': self.making = words[0]; self.macros[words[0]] = []; return
        # a label?
        m = re.match(r'\s*([@A-Za-z_][A-Za-z_0-9]*):', text) or re.match(r'([@A-Za-z_][A-Za-z_0-9]*)(?=\s|$)', text)
        if m and not (m.group(0)[-1] != ':' and (m.group(1).upper() in OPS or m.group(1) in self.macros or first in DIRECTIVES and words[0].upper() != 'ERROR')):
            rest = text[m.end():].strip()
            r = rest.split(None, 1)
            if r and r[0].upper() in ('EQU', '='):
                self.is_label = False
                if m.group(1) not in self.defines: self.label(m.group(1), self.number(r[1]))
                return
            self.label(m.group(1), self.pc)
            text = rest
            if not text: return
        text = text.strip()
        op, args = re.match(r'(\S+)\s*(.*)', text).groups()
        if op in self.macros:
            if deep > 8: raise ValueError('a macro that calls itself')
            for body in self.macros[op]: self.do_text(body, n, deep + 1)
            return
        up = op.upper().lstrip('.')
        if up in DIRECTIVES:
            return self.directive(up, args)
        if up not in OPS: raise ValueError(f'no such instruction: {op}')
        self.instruction(up, args.strip())

    def directive(self, op, args):
        if op == 'ORG': self.pc = self.number(args)
        elif op == 'DB':
            for a in self.split(args):
                if len(a) > 2 and a[0] in '\'"' and a[-1] == a[0] and not (len(a) == 3): self.emit(*a[1:-1].encode('latin-1'))
                elif len(a) == 3 and a[0] == '"': self.emit(ord(a[1]))
                else: self.emit(self.number(a))
        elif op == 'DW':
            for a in self.split(args): v = self.number(a); self.emit(v, v >> 8)
        elif op == 'DS':
            a = self.split(args)
            k = self.number(a[0])
            if len(a) > 1:
                v = self.number(a[1])
                self.emit(*[v] * k)
            else: self.pc += k
        elif op == 'ERROR': self.late.append(f'{args} (line {self.line})')

    def instruction(self, op, args):
        codes, low = OPS[op], args.replace(' ', '').upper()
        if 'imp' in codes:
            if args: raise ValueError(f'{op} takes nothing')
            return self.emit(codes['imp'])
        if low in ('', 'A') and 'acc' in codes: return self.emit(codes['acc'])
        if args[:1] == '#':
            if 'imm' not in codes: raise ValueError(f'{op} takes no #')
            v = self.number(args[1:])
            if not -128 <= v <= 255: raise ValueError(f'{v} is not a byte')
            return self.emit(codes['imm'], v)
        if 'rel' in codes:
            there = self.number(args)
            d = there - self.pc - 2
            if not -128 <= d <= 127: self.late.append(f'the branch to {args} is {d} away (line {self.line})')
            return self.emit(codes['rel'], d)
        if 'zpr' in codes:
            byte, there = self.split(args)
            d = self.number(there) - self.pc - 3
            if not -128 <= d <= 127: self.late.append(f'the branch to {there} is {d} away (line {self.line})')
            return self.emit(codes['zpr'], self.number(byte), d)
        if low.endswith(',X)') and low[0] == '(' and 'iax' in codes:
            v = self.number(args[1:args.rindex(',')])
            return self.emit(codes['iax'], v, v >> 8)
        if low.endswith(',X)') and low[0] == '(': return self.emit(codes['izx'], self.number(args[1:args.rindex(',')]))
        if low.endswith('),Y') and low[0] == '(': return self.emit(codes['izy'], self.number(args[1:args.rindex(')')]))
        if low[0] == '(' and low[-1] == ')' and 'ind' in codes:
            v = self.number(args[1:-1])
            return self.emit(codes['ind'], v, v >> 8)
        if low[0] == '(' and low[-1] == ')' and 'izp' in codes: return self.emit(codes['izp'], self.number(args[1:-1]))
        index = {',X': 'x', ',Y': 'y'}.get(low[-2:], '')
        if index: args = args[:args.rindex(',')]
        short, long_ = 'zp' + index, 'ab' + (index or 's')
        try:
            v = self.value_now(args)
        except Unknown:
            v = None
        if v is not None and 0 <= v < 256 and short in codes: return self.emit(codes[short], v)
        if long_ not in codes:
            if short in codes: return self.emit(codes[short], self.number(args))
            raise ValueError(f'{op} has no such form')
        v = self.number(args)
        self.emit(codes[long_], v, v >> 8)

    def value_now(self, text):
        """The value, if every name in it is given above this line."""
        names, self.names = self.names, {}
        try:
            return self.value(text)
        finally:
            self.names = names

    def run(self):
        for _ in range(9):
            self.one_pass()
            if self.seen == self.names and not self.unknown:
                if self.late: raise SystemExit('\n'.join(self.late))
                return self
            if self.unknown and self.seen == self.names: raise SystemExit(f'not known: {", ".join(sorted(self.unknown))}')
            self.names = self.seen
        raise SystemExit('the addresses do not settle')

    def image(self):
        """The address of the first byte, and all the bytes from there to the last."""
        first, last = min(self.mem), max(self.mem)
        return first, bytes(self.mem.get(x, 0) for x in range(first, last + 1))

    def list_text(self):
        out = []
        for at, data, line in self.listing:
            out.append(f'{at:04X}  {" ".join(f"{b:02X}" for b in data[:8]):<24}{line}'.rstrip())
            for i in range(8, len(data), 8): out.append(f'{at + i:04X}  {" ".join(f"{b:02X}" for b in data[i:i + 8])}')
        return '\n'.join(out) + '\n'


DIRECTIVES = {'ORG', 'DB', 'DW', 'DS', 'EQU', 'ERROR', 'CODE', 'DATA', 'BSS', 'END'}

def assemble(text, **defines):
    return Assembler(text, defines).run()


def main(argv):
    args, defines, out, lst, a1 = [], {}, None, None, None
    it = iter(argv)
    for a in it:
        if a == '-o': out = next(it)
        elif a == '-l': lst = next(it)
        elif a == '--a1': a1 = next(it)
        elif a == '-D':
            k, _, v = next(it).partition('=')
            defines[k] = int(v.lstrip('$'), 16) if v.startswith('$') else int(v, 0)
        else: args.append(a)
    if len(args) != 1:
        print(__doc__); return 2
    asm = assemble(open(args[0], encoding='utf-8').read(), **defines)
    first, data = asm.image()
    if a1:
        start = asm.value(a1)
        data = bytes((first & 255, first >> 8, start & 255, start >> 8)) + data
    if out: open(out, 'wb').write(data)
    if lst: open(lst, 'w', encoding='utf-8').write(asm.list_text())
    print(f'{args[0]}: {len(data)} bytes, ${first:04X} to ${first + len(asm.image()[1]) - 1:04X}')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
