#!/usr/bin/env python3
"""ZX81 BASIC, from a text to a program for the ZX81, and back.

    python3 tools/zx81_basic.py PROGRAM.BAS PROGRAM.P       a text becomes a .P, for the card's folder P
    python3 tools/zx81_basic.py PROGRAM.P                   prints a .P's lines

The text is what LIST shows: 10 PRINT "HELLO". A word is one byte in the ZX81, so it has to be written as the ZX81 writes it, with a
space at each side. What a terminal has no sign for: \\80 is the character with that code, and %A is an A in reverse.

A line in the ZX81 is: its number, high byte first. Its length, low byte first. Its text. And $76, NEWLINE. And behind each number in the
text come six bytes that LIST does not show: $7E, and the number itself in five bytes. So RUN never has to work it out of its digits.
A .P is the ZX81's memory from $4009 on: the system variables, then the program, then the screen, and then the variables of BASIC.
"""
import re
import sys

WORDS = dict(zip([0x40, 0x41, 0x42, 0xC1, 0xC2, *range(0xC4, 0x100)], """RND INKEY$ PI AT TAB
CODE VAL LEN SIN COS TAN ASN ACS ATN LN EXP INT SQR SGN ABS PEEK USR STR$ CHR$ NOT ** OR AND <= >= <> THEN TO STEP LPRINT LLIST STOP SLOW
FAST NEW SCROLL CONT DIM REM FOR GOTO GOSUB INPUT LOAD LIST LET PAUSE NEXT POKE PRINT PLOT RUN SAVE RAND IF CLS UNPLOT CLEAR RETURN
COPY""".split()))
CODES = {w: c for c, w in WORDS.items()}
SIGNS = ' ' + '\0' * 10 + '"£$:?()><=+-*/;,.0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ'       # character 0 on. (1 to 10 are the blocks)
WORD = re.compile('|'.join(re.escape(w) + (r'(?![A-Z0-9])' if w[-1].isalpha() else '') for w in sorted(CODES, key=len, reverse=True)))
NUMBER = re.compile(r'(\d+\.?\d*|\.\d+)(E[+-]?\d+)?')


def five(x):
    """A number as the ZX81 has it: x = m times 2 to the e, with m from 1/2 on and under 1. First e + 128, and then m in 32 bits. Its first
    bit is always 1, so the number's sign is kept in its place: 0, for in a program no number has one."""
    if not x: return bytes(5)
    e = 0
    while x >= 1: x, e = x / 2, e + 1
    while x < .5: x, e = x * 2, e - 1
    m = int(x * (1 << 32) + .5)
    if m >> 32: m, e = m >> 1, e + 1
    return bytes([e + 128]) + (m & 0x7FFFFFFF).to_bytes(4, 'big')


def text(line):
    """A line's text, behind its number, as bytes"""
    out, i, quoted, remark = bytearray(), 0, False, False
    while i < len(line):
        plain = not quoted and not remark
        word = plain and WORD.match(line, i)
        number = plain and not (i and line[i - 1].isalnum()) and NUMBER.match(line, i)
        if line[i] == '\\':
            out.append(int(line[i + 1:i + 3], 16)); i += 3
        elif line[i] == '%':
            out.append(SIGNS.index(line[i + 1]) | 0x80); i += 2
        elif word:
            out.append(CODES[word[0]]); i = word.end(); remark = word[0] == 'REM'
            if remark: i += line[i:i + 1] == ' '
        elif number:
            out += bytes(SIGNS.index(c) for c in number[0]) + b'\x7E' + five(float(number[0])); i = number.end()
        elif line[i] == ' ' and plain: i += 1           # (LIST makes those itself)
        else:
            if line[i] == '"': quoted = not quoted
            out.append(SIGNS.index(line[i])); i += 1
    return bytes(out)


def program(source):
    """The .P of a text"""
    lines = b''
    for line in source.splitlines():
        if line.strip():
            n, rest = re.fullmatch(r'\s*(\d+)\s*(.*?)\s*', line).groups()
            what = text(rest) + b'\x76'
            lines += int(n).to_bytes(2, 'big') + len(what).to_bytes(2, 'little') + what
    screen = 0x407D + len(lines)                        # where the screen begins: a NEWLINE, and 24 lines of 32 spaces and a NEWLINE
    end = screen + 1 + 24 * 33                          # and the variables. There are none: a byte $80 ends them
    word = lambda n: n.to_bytes(2, 'little')
    system = b''.join([
        bytes(3), word(screen), word(screen + 1), word(end), bytes(2),          # VERSN, E_PPC, D_FILE, DF_CC, VARS, DEST
        word(end + 1), word(end + 5), bytes(2), word(end + 6), word(end + 6),   # E_LINE, CH_ADD, X_PTR, STKBOT, STKEND
        bytes(1), word(0x405D), bytes(1), b'\x02', bytes(2), b'\xFF\xFF\xFF\x37',       # BERG, MEM, -, DF_SZ, S_TOP, LAST_K, DEBOUNCE, MARGIN
        word(screen),                                   # NXTLIN: the line to go on with. The screen's place says: none, so it does not start
        bytes(5), word(0x0C8D), bytes(2), b'\xFF\xFF', bytes(2), b'\xBC\x21\x18\x40',   # OLDPPC, FLAGX, STRLEN, T_ADDR, SEED, FRAMES, COORDS, PR_CC, S_POSN, CDFLAG
        bytes(32), b'\x76', bytes(32)])                 # the printer's line, and room to calculate
    assert len(system) == 0x407D - 0x4009, len(system)
    return system + lines + b'\x76' + (bytes(32) + b'\x76') * 24 + b'\x80'


def listing(p):
    """The lines of a .P"""
    at, end, out = 0x407D - 0x4009, int.from_bytes(p[3:5], 'little') - 0x4009, []
    while at < end:
        n, length = int.from_bytes(p[at:at + 2], 'big'), int.from_bytes(p[at + 2:at + 4], 'little')
        line, i, s, quoted, remark = p[at + 4:at + 4 + length], 0, '', False, False
        while i < len(line) - 1:
            c = line[i]
            if c == 0x7E and not remark: i += 6; continue
            if c in WORDS:
                spaces = c > 0xC0 and WORDS[c][0].isalpha()                     # as the ZX81 puts them: RND has none, INT one behind it
                s += (' ' if spaces and c > 0xD8 and s and s[-1] != ' ' else '') + WORDS[c] + ' ' * spaces
                remark = remark or c == 0xEA
            elif c < 64 and (not c or c > 10): s += SIGNS[c]
            elif c > 0x8A and c < 0xC0: s += '%' + SIGNS[c & 0x7F]
            else: s += f'\\{c:02X}'
            i += 1
        out.append(f'{n} {s.rstrip()}')
        at += 4 + length
    return '\n'.join(out) + '\n'


if __name__ == '__main__':
    if len(sys.argv) == 3: open(sys.argv[2], 'wb').write(program(open(sys.argv[1], encoding='utf-8').read()))
    elif len(sys.argv) == 2: sys.stdout.write(listing(open(sys.argv[1], 'rb').read()))
    else: sys.exit(__doc__)
