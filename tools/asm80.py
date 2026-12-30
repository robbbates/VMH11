#!/usr/bin/env python3
"""A small 8080 assembler: enough for CP/M 2.2's own source (ccp.asm, bdos.asm) and for bios.asm.

    python3 tools/asm80.py SOURCE.asm OUT.bin [name=value ...]

The source is in the form of github.com/brouhaha/cpm22 (Macro Assembler AS): labels with or
without a colon, org equ set db dw ds, if else endif, ifdef ifndef, numbers like 0ffh and
1010b, 'c' and "text", $ for where we are, and + - * / & | ~ ( ) in sums. Everything is read
twice, so a name may be used before it is given a value. A name given on the command line
counts as defined: origin=0dd00h.

As a module:  code, origin, names = assemble(text, {'origin': 0xDD00})
"""
import re
import sys

R = dict(b=0, c=1, d=2, e=3, h=4, l=5, m=6, a=7)
RP = dict(b=0, d=1, h=2, sp=3)
PP = dict(b=0, d=1, h=2, psw=3)
CC = dict(nz=0, z=1, nc=2, c=3, po=4, pe=5, p=6, m=7)
PLAIN = dict(nop=0x00, rlc=0x07, rrc=0x0F, ral=0x17, rar=0x1F, daa=0x27, cma=0x2F, stc=0x37, cmc=0x3F,
             hlt=0x76, ret=0xC9, pchl=0xE9, sphl=0xF9, xchg=0xEB, xthl=0xE3, di=0xF3, ei=0xFB)
ALU = dict(add=0, adc=1, sub=2, sbb=3, ana=4, xra=5, ora=6, cmp=7)
ALUI = dict(adi=0, aci=1, sui=2, sbi=3, ani=4, xri=5, ori=6, cpi=7)
WORD = dict(jmp=0xC3, call=0xCD, lda=0x3A, sta=0x32, lhld=0x2A, shld=0x22)
for name, n in CC.items():
    WORD['j' + name] = 0xC2 | n << 3
    WORD['c' + name] = 0xC4 | n << 3
    PLAIN['r' + name] = 0xC0 | n << 3


def split_args(text):
    """Cut at commas that are not inside quotes."""
    out, now, quote = [], '', None
    for ch in text:
        if quote:
            now += ch
            quote = None if ch == quote else quote
        elif ch in '\'"':
            now += ch
            quote = ch
        elif ch == ',':
            out.append(now.strip())
            now = ''
        else:
            now += ch
    if now.strip() or out:
        out.append(now.strip())
    return out


def strip_comment(line):
    out, quote = '', None
    for ch in line:
        if quote:
            quote = None if ch == quote else quote
        elif ch in '\'"':
            quote = ch
        elif ch == ';':
            break
        out += ch
    return out.rstrip()


class Asm:
    def __init__(self, text, given=None):
        self.lines = text.split('\n')
        self.given = {k.lower(): v for k, v in (given or {}).items()}
        self.names = {}
        for self.final in (False, True):
            self.run()

    def value(self, text):
        text = text.strip()

        def token(m):
            t = m[0]
            if t[0] in '\'"':
                return str(ord(t[1]))
            low = t.lower()
            if re.fullmatch(r'[0-9][0-9a-f]*h', low):
                return str(int(low[:-1], 16))
            if re.fullmatch(r'[01]+b', low):
                return str(int(low[:-1], 2))
            if low.isdigit():
                return str(int(low))
            if low == '$':
                return str(self.at)
            if low in self.names:
                return str(self.names[low])
            if self.final:
                raise SystemExit(f'line {self.n}: unknown name {t}')
            return '0'
        text = re.sub(r"'.'|\"[^\"]\"|\$|[A-Za-z_?@.][\w?@.$]*|[0-9][0-9A-Fa-f]*[hHbB]?", token, text)
        text = text.replace('/', '//')
        if not re.fullmatch(r'[\d+\-*/&|~() ]+', text):
            raise SystemExit(f'line {self.n}: cannot read {text}')
        return eval(text) & 0xFFFF

    def put(self, *bytes_):
        for b in bytes_:
            self.code[self.at] = b & 255
            self.at += 1

    def run(self):
        self.code, self.at, self.origin = {}, 0, None
        keep = [True]
        for self.n, raw in enumerate(self.lines, 1):
            line = strip_comment(raw)
            if not line.strip():
                continue
            m = re.match(r'^([A-Za-z_?@.][\w?@.$]*):?', line)
            label = None
            if m and not line[0].isspace():
                label, line = m[1].lower(), line[m.end():]
            words = line.split(None, 1)
            op = words[0].lower() if words else ''
            rest = words[1].strip() if len(words) > 1 else ''
            if op in ('if', 'ifdef', 'ifndef'):
                if not keep[-1]:
                    keep.append(False)
                elif op == 'if':
                    keep.append(bool(self.value(rest)))
                else:
                    keep.append((rest.lower() in self.given or rest.lower() in self.names) == (op == 'ifdef'))
                continue
            if op == 'else':
                keep[-1] = not keep[-1] and keep[-2]
                continue
            if op == 'endif':
                keep.pop()
                continue
            if not keep[-1]:
                continue
            if op in ('equ', 'set'):
                self.names[label] = self.value(rest)
                continue
            if label:
                if self.final and self.names.get(label) != self.at:
                    raise SystemExit(f'line {self.n}: {label} moved')
                self.names[label] = self.at
            if not op or op in ('title', '.cpu', 'page', 'end', 'cpu'):
                continue
            args = split_args(rest)
            if op == 'org':
                self.at = self.value(rest)
                if self.origin is None:
                    self.origin = self.at
            elif op == 'ds':
                self.at += self.value(args[0])
            elif op == 'db':
                for a in args:
                    if len(a) > 3 and a[0] in '\'"' and a[-1] == a[0]:
                        self.put(*a[1:-1].encode('latin1'))
                    else:
                        self.put(self.value(a))
            elif op == 'dw':
                for a in args:
                    v = self.value(a)
                    self.put(v, v >> 8)
            else:
                self.instruction(op, [a.lower() for a in args], args)

    def instruction(self, op, a, raw):
        v = self.value
        if op in PLAIN:
            self.put(PLAIN[op])
        elif op == 'mov':
            self.put(0x40 | R[a[0]] << 3 | R[a[1]])
        elif op == 'mvi':
            self.put(0x06 | R[a[0]] << 3, v(raw[1]))
        elif op == 'lxi':
            w = v(raw[1])
            self.put(0x01 | RP[a[0]] << 4, w, w >> 8)
        elif op in ('inr', 'dcr'):
            self.put((0x04 if op == 'inr' else 0x05) | R[a[0]] << 3)
        elif op in ('inx', 'dcx', 'dad'):
            self.put(dict(inx=0x03, dcx=0x0B, dad=0x09)[op] | RP[a[0]] << 4)
        elif op in ('ldax', 'stax'):
            self.put((0x0A if op == 'ldax' else 0x02) | RP[a[0]] << 4)
        elif op in ('push', 'pop'):
            self.put((0xC5 if op == 'push' else 0xC1) | PP[a[0]] << 4)
        elif op in ALU:
            self.put(0x80 | ALU[op] << 3 | R[a[0]])
        elif op in ALUI:
            self.put(0xC6 | ALUI[op] << 3, v(raw[0]))
        elif op in WORD:
            w = v(raw[0])
            self.put(WORD[op], w, w >> 8)
        elif op == 'rst':
            self.put(0xC7 | v(raw[0]) << 3)
        elif op in ('in', 'out'):
            self.put(0xDB if op == 'in' else 0xD3, v(raw[0]))
        else:
            raise SystemExit(f'line {self.n}: unknown instruction {op}')


def assemble(text, given=None):
    """Returns the bytes from the first to the last one stored (gaps are 0), where they start, and the names."""
    a = Asm(text, given)
    first, last = min(a.code), max(a.code)
    return bytes(a.code.get(i, 0) for i in range(first, last + 1)), first, a.names


if __name__ == '__main__':
    given = {}
    for pair in sys.argv[3:]:
        name, _, value = pair.partition('=')
        given[name] = 1
    text = open(sys.argv[1], encoding='latin1').read()
    a = Asm(text, given)
    for pair in sys.argv[3:]:           # a name given a value: it is as if the source began with name equ value
        name, _, value = pair.partition('=')
        if value:
            a = Asm(f'{name}\tequ\t{value}\n' + text, given)
    first, last = min(a.code), max(a.code)
    open(sys.argv[2], 'wb').write(bytes(a.code.get(i, 0) for i in range(first, last + 1)))
    print(f'{sys.argv[2]}: ${first:04X} to ${last:04X}, {last - first + 1} bytes')
