#!/usr/bin/env python3
"""Assemble a program for the RCA 1802.

    python3 tools/asm1802.py blink.a18                  says how long it is, and shows the listing
    python3 tools/asm1802.py blink.a18 blink.bin        and writes its bytes, from the first ORG on

RCA's own names for the instructions. One instruction to a line, a name with a colon is a label, and behind a semicolon is a note.

        ORG  0000               ; numbers are hex, as on the ELF's keys: 12 is 18. #10 is ten in decimal, and 'A' a letter
START:  LDI  >MSG               ; >NAME is the high half of an address, and <NAME the low one
        BR   LOOP               ; a short branch has to stay in its page, and it is said if it does not
MSG:    DB   "HELLO",0          ; bytes. A name there stands for both halves of its address
TEN  =  0A                      ; a name for a number
        PAGE                    ; on to the start of the next page
        CALL PRINT              ; SEP 4 and an address, as in RCA's book. RETN is SEP 5
"""
import re
import sys

ONE = {'IDL': 0x00, 'IRX': 0x60, 'RET': 0x70, 'DIS': 0x71, 'LDXA': 0x72, 'STXD': 0x73, 'ADC': 0x74, 'SDB': 0x75, 'SHRC': 0x76, 'RSHR': 0x76, 'SMB': 0x77,
       'SAV': 0x78, 'MARK': 0x79, 'REQ': 0x7A, 'SEQ': 0x7B, 'SHLC': 0x7E, 'RSHL': 0x7E, 'NOP': 0xC4, 'LSNQ': 0xC5, 'LSNZ': 0xC6, 'LSNF': 0xC7, 'LSKP': 0xC8,
       'LSIE': 0xCC, 'LSQ': 0xCD, 'LSZ': 0xCE, 'LSDF': 0xCF, 'LDX': 0xF0, 'OR': 0xF1, 'AND': 0xF2, 'XOR': 0xF3, 'ADD': 0xF4, 'SD': 0xF5, 'SHR': 0xF6,
       'SM': 0xF7, 'SHL': 0xFE, 'SKP': 0x38, 'RETN': 0xD5}
REG = {'LDN': 0x00, 'INC': 0x10, 'DEC': 0x20, 'LDA': 0x40, 'STR': 0x50, 'OUT': 0x60, 'INP': 0x68, 'GLO': 0x80, 'GHI': 0x90, 'PLO': 0xA0, 'PHI': 0xB0,
       'SEP': 0xD0, 'SEX': 0xE0}
IMMEDIATE = {'ADCI': 0x7C, 'SDBI': 0x7D, 'SMBI': 0x7F, 'LDI': 0xF8, 'ORI': 0xF9, 'ANI': 0xFA, 'XRI': 0xFB, 'ADI': 0xFC, 'SDI': 0xFD, 'SMI': 0xFF}
SHORT = {'BR': 0x30, 'BQ': 0x31, 'BZ': 0x32, 'BDF': 0x33, 'BPZ': 0x33, 'BGE': 0x33, 'B1': 0x34, 'B2': 0x35, 'B3': 0x36, 'B4': 0x37, 'BNQ': 0x39, 'BNZ': 0x3A,
         'BNF': 0x3B, 'BM': 0x3B, 'BL': 0x3B, 'BN1': 0x3C, 'BN2': 0x3D, 'BN3': 0x3E, 'BN4': 0x3F}
LONG = {'LBR': 0xC0, 'LBQ': 0xC1, 'LBZ': 0xC2, 'LBDF': 0xC3, 'LBNQ': 0xC9, 'LBNZ': 0xCA, 'LBNF': 0xCB, 'CALL': 0xD4}


class Wrong(Exception):
    pass


def parts(text):
    """Cut at the commas, but not at one in quotes"""
    return [p.strip() for p in re.findall(r'(?:"[^"]*"|\'[^\']\'|[^,"])+', text)]


class Program:
    def __init__(self, text):
        self.names, self.start = {}, None
        for last in (False, True, True):                # (twice for the names, for a name may come before what it stands for)
            self.last = last
            self.go(text)

    def value(self, text):
        text = text.strip()
        if text[:1] in ('<', '>'):
            v = self.value(text[1:])
            return v >> 8 if text[0] == '>' else v & 255
        total, sign = 0, 1
        for word in re.findall(r"'.'|#\d+|\w+|[+-]|\S", text):
            if word in '+-':
                sign = 1 if word == '+' else -1
                continue
            if word[0] == "'":
                v = ord(word[1])
            elif word[0] == '#':
                v = int(word[1:])
            elif word in self.names:
                v = self.names[word]
            elif re.fullmatch(r'[0-9][0-9A-Fa-f]*', word):
                v = int(word, 16)
            elif word == 'HERE':
                v = self.at
            elif not self.last:
                v = 0
            elif re.fullmatch(r'[0-9A-Fa-f]+', word):
                raise Wrong(f'{word}: no such name. A number that begins with a letter is written 0{word}')
            else:
                raise Wrong(f'{word}: no such name')
            total, sign = total + sign * v, 1
        return total

    def byte(self, text):
        v = self.value(text)
        if self.last and not -128 <= v < 256:
            raise Wrong(f'{text} is {v:X}: that is no byte')
        return v & 255

    def one(self, op, rest):
        if op in ONE:
            if rest:
                raise Wrong(f'{op} takes nothing behind it')
            return [ONE[op]]
        if not rest:
            raise Wrong(f'{op}: what is that, or what is missing behind it?')
        if op in REG:
            n = int(rest.lstrip('Rr'), 16) if re.fullmatch(r'[Rr]?[0-9A-Fa-f]', rest) else self.value(rest)
            if op in ('OUT', 'INP') and not 1 <= n <= 7 or op == 'LDN' and n == 0 or n > 15:
                raise Wrong(f'there is no {op} {rest}')
            return [REG[op] + n]
        if op in IMMEDIATE:
            return [IMMEDIATE[op], self.byte(rest)]
        if op == 'TRAP':                                # no instruction of an 1802: it calls VMH11's ROM (1802.asm)
            return [0x68, self.byte(rest)]
        if op in SHORT:
            to = self.value(rest)
            if self.last and to >> 8 != self.at + 1 >> 8:
                raise Wrong(f'{op} {rest}: from {self.at:04X} to {to:04X} is another page')
            return [SHORT[op], to & 255]
        if op in LONG:
            to = self.value(rest)
            return [LONG[op], to >> 8 & 255, to & 255]
        if op == 'DB':
            out = []
            for p in parts(rest):
                if p[0] == '"':
                    out += p[1:-1].encode('latin-1')
                elif re.fullmatch(r'[A-Za-z_]\w*', p) and (p in self.names or not self.last):
                    v = self.value(p)
                    out += [v >> 8, v & 255]
                else:
                    out.append(self.byte(p))
            return out
        raise Wrong(f'{op}: no such instruction')

    def go(self, text):
        self.at, self.rows = 0, []
        for number, line in enumerate(text.split('\n'), 1):
            try:
                self.line(line)
            except Wrong as e:
                raise SystemExit(f'line {number}: {e}\n    {line.strip()}')

    def line(self, line):
        code = re.match(r"""(?:"[^"]*"|'.'|[^;"])*""", line)[0].rstrip()
        m = re.match(r'\s*(\w+)\s*=\s*(.+)$', code)
        if m:
            self.names[m[1]] = self.value(m[2])
            self.rows.append((None, [], line))
            return
        m = re.match(r'\s*(\w+):', code)
        if m:
            self.names[m[1]] = self.at
            code = code[m.end():]
        words = code.split(None, 1)
        if not words:
            self.rows.append((self.at if m else None, [], line))
            return
        op, rest = words[0].upper(), words[1].strip() if len(words) > 1 else ''
        if op in ('ORG', 'PAGE'):
            self.at = self.value(rest) if op == 'ORG' else self.at + 255 & 0xFF00
            self.rows.append((self.at, [], line))
            return
        made = self.one(op, rest)
        self.rows.append((self.at, made, line))
        self.at += len(made)

    def image(self, first=None):
        """Its bytes, from the lowest address on, with 0 wherever nothing stands"""
        rows = [(at, made) for at, made, _ in self.rows if made]
        low = min(at for at, _ in rows) if first is None else first
        out = bytearray(max(at + len(made) for at, made in rows) - low)
        for at, made in rows:
            out[at - low:at - low + len(made)] = bytes(made)
        return low, bytes(out)

    def listing(self):
        out = []
        for at, made, line in self.rows:
            out.append(f'{"    " if at is None else f"{at:04X}"}  {bytes(made[:4]).hex(" ").upper():12} {line}'.rstrip())
            for i in range(4, len(made), 4):
                out.append(f'{at + i:04X}  {bytes(made[i:i + 4]).hex(" ").upper()}')
        return '\n'.join(out)


def assemble(path):
    return Program(open(path).read())


if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    program = assemble(sys.argv[1])
    print(program.listing())
    first, made = program.image()
    print(f'\n{len(made)} bytes, from {first:04X}')
    if len(sys.argv) > 2:
        open(sys.argv[2], 'wb').write(made)
