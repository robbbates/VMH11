#!/usr/bin/env python3
"""A small assembler for the 6809, in plain Python: for the FLEX commands of our own in banks/computers/flex/software/ (B8S.ASM).
It reads the source as TSC's assembler for FLEX, ASMB, does, so that a source assembles the same with both.

    python3 tools/asm09.py SOURCE [-o OUT.CMD] [-b OUT.bin] [-l OUT.lst] [-D NAME=VALUE ...]

-o writes a FLEX command file (the bytes in records, and the start that END names); -b the bytes alone, from
the first to the last; -l a listing. -D sets a name, whatever an EQU in the source says.

What it reads:

  a line      LABEL OPERATION OPERAND COMMENT. A label starts in the first column; the operation does not.
              The operand has no spaces in it (but in FCC's text); what follows it is the comment. A line
              that starts with * is a comment, and so is an empty one
  numbers     $1F %101 31 'c       * alone is the address of the line
  sums        + - * / & |, from left to right, no brackets: as ASMB has them
  directives  NAME EQU x   ORG x   FCB x,...   FDB x,...   FCC /text/   RMB n   END [start]
              NAM, TTL, OPT, SPC, PAG and SETDP are read and do nothing
  operands    #x, an address, <x for the short (direct) form, >x for the long one, and the indexed forms:
              ,R  x,R  A,R B,R D,R  ,R+ ,R++ ,-R ,--R  x,PCR  and each of those in [ ], and [x]

An address that is known on the line and is below $100 takes the direct form, as ASMB does: so keep a name's
EQU above the lines that use it. An offset that is known on the line takes the shortest form that holds it;
one that is not known yet takes 16 bits."""
import os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

# ---- the instructions: (prefix, code) of the immediate form; the others are 16, 32 and 48 on
GEN8 = dict(SUBA=0x80, CMPA=0x81, SBCA=0x82, ANDA=0x84, BITA=0x85, LDA=0x86, STA=0x87, EORA=0x88, ADCA=0x89,
            ORA=0x8A, ADDA=0x8B, SUBB=0xC0, CMPB=0xC1, SBCB=0xC2, ANDB=0xC4, BITB=0xC5, LDB=0xC6, STB=0xC7,
            EORB=0xC8, ADCB=0xC9, ORB=0xCA, ADDB=0xCB)
GEN16 = dict(SUBD=(0, 0x83), CMPX=(0, 0x8C), LDX=(0, 0x8E), STX=(0, 0x8F), ADDD=(0, 0xC3), LDD=(0, 0xCC),
             STD=(0, 0xCD), LDU=(0, 0xCE), STU=(0, 0xCF), CMPD=(0x10, 0x83), CMPY=(0x10, 0x8C),
             LDY=(0x10, 0x8E), STY=(0x10, 0x8F), LDS=(0x10, 0xCE), STS=(0x10, 0xCF), CMPU=(0x11, 0x83),
             CMPS=(0x11, 0x8C), JSR=(0, 0x8D))
NO_IMM = {'STA', 'STB', 'STD', 'STX', 'STU', 'STY', 'STS', 'JSR'}
MEM = dict(NEG=0, COM=3, LSR=4, ROR=6, ASR=7, ASL=8, LSL=8, ROL=9, DEC=0xA, INC=0xC, TST=0xD, JMP=0xE, CLR=0xF)
INH = dict(NOP=0x12, SYNC=0x13, DAA=0x19, SEX=0x1D, RTS=0x39, ABX=0x3A, RTI=0x3B, MUL=0x3D, SWI=0x3F,
           SWI2=0x103F, SWI3=0x113F)
for _n, _c in MEM.items():
    if _n != 'JMP':
        INH[_n + 'A'], INH[_n + 'B'] = 0x40 + _c, 0x50 + _c
IMM8 = dict(ORCC=0x1A, ANDCC=0x1C, CWAI=0x3C)
LEA = dict(LEAX=0x30, LEAY=0x31, LEAS=0x32, LEAU=0x33)
STACK = dict(PSHS=0x34, PULS=0x35, PSHU=0x36, PULU=0x37)
PAIR = dict(EXG=0x1E, TFR=0x1F)
BRANCH = {}
for _i, _n in enumerate('RA RN HI LS CC CS NE EQ VC VS PL MI GE LT GT LE'.split()):
    BRANCH['B' + _n] = (0x20 + _i, (0x10, 0x20 + _i))
BRANCH.update(BHS=BRANCH['BCC'], BLO=BRANCH['BCS'])
BRANCH['BRA'] = (0x20, (0x16,))
BRANCH['BSR'] = (0x8D, (0x17,))
INDEX = dict(X=0, Y=1, U=2, S=3)
REG = dict(D=0, X=1, Y=2, U=3, S=4, PC=5, A=8, B=9, CC=10, DP=11)
PUSH = dict(CC=1, A=2, B=4, D=6, DP=8, X=0x10, Y=0x20, U=0x40, S=0x40, PC=0x80)
DIRECTIVES = {'EQU', 'ORG', 'FCB', 'FDB', 'FCC', 'RMB', 'END', 'NAM', 'TTL', 'OPT', 'SPC', 'PAG', 'SETDP'}

TOKEN = re.compile(r"\s*(?:(?P<char>'.)|(?P<hex>\$[0-9A-Fa-f]+)|(?P<bin>%[01]+)|(?P<dec>[0-9]+)"
                   r"|(?P<name>[A-Za-z_.][A-Za-z_0-9.$]*)|(?P<op>[-+*/&|]))")


class Unknown(Exception):
    pass


class Assembler:
    def __init__(self, text, defines=None):
        self.lines = text.replace('\r\n', '\n').replace('\r', '\n').split('\n')
        self.defines = dict(defines or {})
        self.names = {}

    # ---- sums
    def value(self, text):
        """What a sum comes to, from left to right. A name that is not known yet raises Unknown."""
        if not text:
            raise ValueError('a value is missing')
        at, total, op, want = 0, 0, '+', True
        while at < len(text):
            m = TOKEN.match(text, at)
            if not m:
                raise ValueError(f'cannot read {text!r}')
            at = m.end()
            kind, t = m.lastgroup, m.group(m.lastgroup)
            if want:
                if kind == 'op' and t == '*': v = self.pc
                elif kind == 'op' and t == '-' and m.start() == 0:
                    op = '-'; continue                  # a minus in front: 0 - the value
                elif kind == 'char': v = ord(t[1])
                elif kind == 'hex': v = int(t[1:], 16)
                elif kind == 'bin': v = int(t[1:], 2)
                elif kind == 'dec': v = int(t)
                elif kind == 'name':
                    if t not in self.seen and t not in self.names: raise Unknown(t)
                    v = self.seen.get(t, self.names.get(t))
                else:
                    raise ValueError(f'a value is missing in {text!r}')
                total = {'+': total + v, '-': total - v, '*': total * v, '/': total // v if v else 0,
                         '&': total & v, '|': total | v}[op]
                want = False
            else:
                if kind != 'op': raise ValueError(f'an operator is missing in {text!r}')
                op, want = t, True
        if want: raise ValueError(f'{text!r} ends with an operator')
        return total

    def number(self, text):
        """The same, but 0 for a name that is not known yet: the next time round it is."""
        try:
            return self.value(text)
        except Unknown as e:
            self.unknown.add(str(e))
            return 0

    def known(self, text):
        """The value if every name in it is above this line, or None."""
        names, self.names = self.names, {}
        try:
            return self.value(text)
        except Unknown:
            return None
        finally:
            self.names = names

    # ---- one pass over the source
    def emit(self, *bytes_):
        for b in bytes_:
            if self.pc > 0xFFFF: raise ValueError('past $FFFF')
            self.mem[self.pc] = b & 255
            self.out.append(b & 255)
            self.pc += 1

    def word(self, v):
        self.emit(v >> 8, v)

    def one_pass(self):
        self.pc, self.mem, self.seen, self.unknown, self.late = 0, {}, dict(self.defines), set(), []
        self.listing, self.start, self.ended = [], None, False
        for n, line in enumerate(self.lines, 1):
            if self.ended: break
            at, self.out = self.pc, []
            try:
                self.do_line(line)
            except (ValueError, KeyError) as e:
                raise SystemExit(f'line {n}: {line.strip()}\n  {e}')
            self.listing.append((at, self.out, line))

    def do_line(self, line):
        line = line.rstrip()
        if not line.strip() or line[0] == '*': return
        label = None
        if not line[0].isspace():
            label, _, line = line.partition(' ')
            if '\t' in label: label, _, rest = label.partition('\t'); line = rest + ' ' + line
        parts = line.split(None, 1)
        if not parts:
            return self.mark(label, self.pc)
        op = parts[0].upper()
        rest = parts[1] if len(parts) > 1 else ''
        if op == 'FCC':
            rest = rest.lstrip()
        else:
            rest = rest.split(None, 1)[0] if rest.split() else ''
        if op == 'EQU':
            if label not in self.defines: self.mark(label, self.number(rest))
            return
        if label: self.mark(label, self.pc)
        if op in DIRECTIVES: return self.directive(op, rest)
        self.instruction(op, rest)

    def mark(self, name, v):
        if name in self.seen and self.seen[name] != v and name not in self.defines:
            raise ValueError(f'{name} is there twice')
        self.seen[name] = v

    def directive(self, op, args):
        if op == 'ORG': self.pc = self.number(args)
        elif op == 'RMB': self.pc += self.number(args)
        elif op == 'FCB':
            for a in args.split(','): self.emit(self.number(a))
        elif op == 'FDB':
            for a in args.split(','): self.word(self.number(a))
        elif op == 'FCC':
            if not args: raise ValueError('FCC wants its text between two of the same character')
            end = args.find(args[0], 1)
            if end < 0: raise ValueError('the text has no end')
            self.emit(*args[1:end].encode('latin-1'))
        elif op == 'END':
            self.ended = True
            if args: self.start = self.number(args)

    # ---- the instructions
    def code(self, prefix, code):
        if prefix: self.emit(prefix)
        self.emit(code)

    def instruction(self, op, args):
        if op in INH:
            c = INH[op]
            return self.code(c >> 8, c & 255)
        if op in IMM8:
            if args[:1] != '#': raise ValueError(f'{op} takes #')
            return self.emit(IMM8[op], self.number(args[1:]))
        if op in BRANCH:
            return self.branch(op, args)
        if op.startswith('LB') and 'B' + op[2:] in BRANCH:
            return self.long_branch(op, args)
        if op in PAIR:
            a, b = args.upper().split(',')
            return self.emit(PAIR[op], REG[a] << 4 | REG[b])
        if op in STACK:
            mask = 0
            for r in args.upper().split(','):
                if r in ('S', 'U') and r == op[-1]: raise ValueError(f'{op} cannot push or pull {r}')
                mask |= PUSH[r]
            return self.emit(STACK[op], mask)
        if op in LEA:
            return self.indexed(0, LEA[op], args)
        if op in MEM:
            c = MEM[op]
            return self.memory(0, c, 0x60 + c, 0x70 + c, args)
        if op in GEN8:
            return self.general(0, GEN8[op], args, 1, op)
        if op in GEN16:
            p, c = GEN16[op]
            return self.general(p, c, args, 2, op)
        raise ValueError(f'no such instruction: {op}')

    def general(self, prefix, code, args, size, op):
        if args[:1] == '#':
            if op in NO_IMM: raise ValueError(f'{op} takes no #')
            v = self.number(args[1:])
            self.code(prefix, code)
            return self.emit(v) if size == 1 else self.word(v)
        return self.memory(prefix, code + 0x10, code + 0x20, code + 0x30, args)

    def memory(self, prefix, direct, idx, ext, args):
        if ',' in args or args[:1] == '[':
            return self.indexed(prefix, idx, args)
        if args[:1] == '<':
            self.code(prefix, direct); return self.emit(self.number(args[1:]))
        if args[:1] == '>':
            self.code(prefix, ext); return self.word(self.number(args[1:]))
        v = self.known(args)
        if v is not None and 0 <= v < 256:
            self.code(prefix, direct); return self.emit(v)
        self.code(prefix, ext); self.word(self.number(args))

    def indexed(self, prefix, code, args):
        self.code(prefix, code)
        ind = 0
        if args[:1] == '[':
            if args[-1:] != ']': raise ValueError('a [ without its ]')
            args, ind = args[1:-1], 0x10
            if ',' not in args:
                self.emit(0x9F); return self.word(self.number(args))
        off, reg = args.rsplit(',', 1)
        r = reg.upper()
        if r in ('PCR', 'PC'):
            target = self.known(off)
            if target is not None and -128 <= target - (self.pc + 2) <= 127:
                return self.emit(0x8C | ind, target - (self.pc + 2))
            v = self.number(off) - (self.pc + 3)
            self.emit(0x8D | ind); return self.word(v)
        for form, bits in (('++', 1), ('+', 0)):
            if r.endswith(form):
                if off: raise ValueError('no offset with ,R+')
                if bits == 0 and ind: raise ValueError('[,R+] is not a 6809 form')
                return self.emit(0x80 | INDEX[r[:-len(form)]] << 5 | ind | bits)
        for form, bits in (('--', 3), ('-', 2)):
            if r.startswith(form):
                if off: raise ValueError('no offset with ,-R')
                if bits == 2 and ind: raise ValueError('[,-R] is not a 6809 form')
                return self.emit(0x80 | INDEX[r[len(form):]] << 5 | ind | bits)
        rr = INDEX[r] << 5
        if off.upper() in ('A', 'B', 'D'):
            return self.emit(0x80 | rr | ind | dict(A=6, B=5, D=0xB)[off.upper()])
        if off == '':
            return self.emit(0x84 | rr | ind)
        v = self.known(off)
        if v == 0: return self.emit(0x84 | rr | ind)
        if v is not None and -16 <= v <= 15 and not ind: return self.emit(rr | v & 31)
        if v is not None and -128 <= v <= 127: return self.emit(0x88 | rr | ind, v)
        self.emit(0x89 | rr | ind); self.word(self.number(off))

    def branch(self, op, args):
        short = BRANCH[op][0]
        there = self.number(args)
        d = there - (self.pc + 2)
        if not -128 <= d <= 127: self.late.append(f'the branch to {args} is {d} away')
        self.emit(short, d)

    def long_branch(self, op, args):
        codes = BRANCH['B' + op[2:]][1]
        there = self.number(args)
        self.emit(*codes)
        self.word(there - (self.pc + 2))

    def run(self):
        for _ in range(9):
            self.one_pass()
            if self.seen == self.names and not self.unknown:
                if self.late: raise SystemExit('\n'.join(self.late))
                return self
            if self.unknown and self.seen == self.names: raise SystemExit(f'not known: {", ".join(sorted(self.unknown))}')
            self.names = self.seen
        raise SystemExit('the addresses do not settle')

    # ---- what comes out
    def image(self):
        """The address of the first byte, and all the bytes from there to the last."""
        first, last = min(self.mem), max(self.mem)
        return first, bytes(self.mem.get(x, 0) for x in range(first, last + 1))

    def runs(self):
        """The bytes in runs of addresses that follow on: [(address, bytes)]."""
        out = []
        for a in sorted(self.mem):
            if out and out[-1][0] + len(out[-1][1]) == a: out[-1][1].append(self.mem[a])
            else: out.append((a, [self.mem[a]]))
        return [(a, bytes(b)) for a, b in out]

    def list_text(self):
        out = []
        for at, data, line in self.listing:
            out.append(f'{at:04X}  {" ".join(f"{b:02X}" for b in data[:6]):<18}{line}'.rstrip())
            for i in range(6, len(data), 6): out.append(f'{at + i:04X}  {" ".join(f"{b:02X}" for b in data[i:i + 6])}')
        return '\n'.join(out) + '\n'


def assemble(text, **defines):
    return Assembler(text, defines).run()


def main(argv):
    args, defines, out, binary, lst = [], {}, None, None, None
    it = iter(argv)
    for a in it:
        if a == '-o': out = next(it)
        elif a == '-b': binary = next(it)
        elif a == '-l': lst = next(it)
        elif a == '-D':
            k, _, v = next(it).partition('=')
            defines[k] = int(v[1:], 16) if v.startswith('$') else int(v, 0)
        else: args.append(a)
    if len(args) != 1:
        print(__doc__); return 2
    asm = assemble(open(args[0], encoding='latin-1').read(), **defines)
    first, data = asm.image()
    if out:
        import flexdisk
        open(out, 'wb').write(flexdisk.program(asm.runs(), asm.start))
    if binary: open(binary, 'wb').write(data)
    if lst: open(lst, 'w', encoding='latin-1').write(asm.list_text())
    print(f'{args[0]}: {len(asm.mem)} bytes, ${first:04X} to ${first + len(data) - 1:04X}')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
