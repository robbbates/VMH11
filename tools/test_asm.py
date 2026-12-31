#!/usr/bin/env python3
"""The assembler, tools/asm.py: does it write the bytes that gal/steps.txt gives?

    python3 tools/test_asm.py

  codes   every one of the machine's instructions as a line of source, in a program that has them
          all. Each must come out as the code that gal/steps.txt has for it, with as many bytes
  forms   small programs in which LDA X, STA X and XOR X may be a register's or may not: through
          labels, both ways at a jump, across a call. The answer to each is written here by hand
  jumps   which jumps are short, at the ends of a page
  share   which routines may have the same cells for their ways back, and which may not
  places  two layouts that have places in odd spots, and must be taken
  macros  a macro with labels, a PLACE and a LOOSE in it is the same as its lines written out by hand
  stops   what the assembler must refuse, and that it says why
"""
import re
import sys

import asm
import steps

OPS = ['LDA', 'AND', 'OR', 'XOR', 'ADD', 'ADC', 'SUB', 'SBB']
JUMPS = ['JMP', 'JCZ', 'JZ', 'JNZ', 'JC', 'JNC', 'JN', 'JNN']
CELL = 0x35                         # no register
fails = 0


def fail(what):
    global fails
    fails += 1
    print('  FAIL ' + what)


def assemble(source):
    return asm.Assembler(source)


def at(name):
    return next(c for c in steps.codes() if c.written == name)


def reg(op, number, rest=''):
    """The code of an instruction on a register, such as reg('LDA', 3)."""
    c = next(c for c in steps.codes() if re.fullmatch(re.escape(op) + r' [(]?[rvi][)]?' + re.escape(rest), c.written) and number & 8 in (c.first & 8, c.last & 8))
    return c.first | number


def every():
    """(a line of source, its bytes) for each code there is. The jumps go to HERE, which is the next line."""
    out = []
    for c in steps.codes():
        for byte in range(c.first, c.last + 1):
            f, r, w = byte & 7, byte & 15, c.written
            r = r & 7 if ' v' in w else r | 8 if w[:2] == 'NX' else r           # (v is a register from 0 to 7, i one from 8 to 15)
            if w == 'Jcc label':
                line, rest = f'{JUMPS[f]} FAR', ['far']
            elif w == 'Jcc label (short)':
                line, rest = f'{JUMPS[f]} HERE{byte}\nHERE{byte}:', ['near']
            elif w == 'DISP':
                line, rest = 'DISP' + (' ' + JUMPS[f] if f else ''), []
            elif w == 'block':
                line, rest = 'INM\n STI #7\n STI #8\n STI #0\n INM', [7, 8, 0]
            elif w == 'CALL X':
                line, rest = 'CALL FAR', ['call']
            elif w == 'RET X':
                line, rest = 'RET FAR', [0x40]
            elif w[:2] == 'NX':                         # these two only have a register's form
                line, rest = f'{w[:3]} {r}', []
            elif byte >= 0x80:                          # a register, asked for as such where that matters
                line = re.sub(r'(?<=[ (])[rvi]\b', str(r), w).replace('#n', '#$5A').replace('#p', '#$07')
                line += '+' if w in ('LDA r', 'STA r', 'XOR v') else ''
                rest = [0x5A] if '#n' in w else [0x07] if '#p' in w else []
            else:
                name = OPS[f] + ('S' if w.startswith('opS') else '')
                line = w.replace('opS', name).replace('op', name).replace('cell', str(CELL))
                rest = [CELL] if 'cell' in w else []
                for what, number in (('#n', 0x5A), ('#p', 0x07), ('#a', 0x11), ('#b', 0x22)):
                    if what in line:
                        line = line.replace(what, f'#{number}')
                        rest.append(number)
            out.append((line, byte, rest, c))
    return out


def codes():
    lines = every()
    source = 'R_FAR = $40\nSTART:\n' + ''.join(f' {line}\n' for line, *_ in lines) + ' JMP START\n ORG $3800\nFAR: RET FAR\n'
    out = assemble(source.replace('\n HERE', '\nHERE'))
    rom, address, seen = out.rom, 0, set()
    inm = at('INM').first
    for line, byte, rest, c in lines:
        if c.written == 'block':                        # it stands between two INM, so that nothing joins it
            address += 1
        if rest == ['far']:
            rest = [0x38, 0x00]
        elif rest == ['near'] or rest == ['call']:
            rest = [address + 2 & 255] if rest == ['near'] else [0x40, address + 6 >> 8, address + 6 & 255, 0x38, 0x00]
            if address + 1 >> 8 != address + 2 >> 8 and c.written.endswith('(short)'):
                rest = None                             # (the next line is in the next page: it cannot be short)
        if rest is None:
            byte, rest = at('Jcc label').first + (byte & 7), [address + 3 >> 8, address + 3 & 255]
        else:
            seen.add(byte)
        got = rom[address:address + 1 + len(rest)]
        if got != [byte] + rest:
            fail(f'{line!r} at ${address:04X}: {bytes(got).hex(" ")}, not {bytes([byte] + rest).hex(" ")}')
            return
        if c.bytes.isdigit() and c.written != 'Jcc label (short)' and int(c.bytes) != len(got):
            fail(f'{line!r}: {len(got)} bytes, and gal/steps.txt says {c.bytes}')
        address += len(got) + (1 if c.written == 'block' else 0)
        if c.written == 'block' and rom[address - 1] != inm:
            fail('the block does not end where it should')
    missing = {i for c in steps.codes() for i in range(c.first, c.last + 1)} - seen
    if missing:
        fail('never written: ' + ' '.join(f'${i:02X}' for i in sorted(missing)))
    print(f'codes: {len(seen)} of them, in {address} bytes')


FORMS = [                           # (what, the lines, is the first X a register's?)
    ('nothing looks', 'LDA X\n LDA Y\n RET S', True),
    ('the old way of storing back', 'LDA X\n ADD #1\n STA M+\n RET S', False),
    ('STA, and then the cell after it', 'STA X\n LDA M+\n RET S', False),
    ('XOR, and then M+', 'XOR X\n XOR M+\n RET S', False),
    ('LMH leaves the low half alone', 'LDA X\n LMH #4\n STA M+\n RET S', False),
    ('LML sets it', 'LDA X\n LML A,#7\n LDA M+\n RET S', True),
    ('LML M+ uses it first', 'LDA X\n LML M+\n RET S', False),
    ('LML M+,#p too', 'LDA X\n LML M+,#7\n RET S', False),
    ('LMP uses it', 'LDA X\n LMP\n RET S', False),
    ('LMPA uses it', 'LDA X\n LMPA\n RET S', False),
    ('LMPD uses it', 'LDA X\n LMPD', False),
    ('STI uses it', 'LDA X\n STI #3\n RET S', False),
    ('INM uses it', 'LDA X\n INM\n RET S', False),
    ('DISP uses it', 'LDA X\n DISP', False),
    ('RET sets it', 'LDA X\n RET S', True),
    ('CALL sets it, to the cells of what it calls', 'LDA X\n CALL T\n STA M+\n RET S', True),
    ('a label changes nothing', 'LDA X\nL1: ADD #1\nL2: STA M+\n RET S', False),
    ('a jump that is always taken', 'LDA X\n JMP L1\n STA M+\nL1: RET S', True),
    ('and to where MAR is used', 'LDA X\n JMP L1\nL2: RET S\nL1: STA M+\n JMP L2', False),
    ('taken: MAR is used', 'LDA X\n JZ L1\n RET S\nL1: STA M+\n RET S', False),
    ('not taken: MAR is used', 'LDA X\n JZ L1\n STA M+\nL1: RET S', False),
    ('neither way', 'LDA X\n JZ L1\n LDM Y\n STA M+\nL1: RET S', True),
    ('two jumps on', 'LDA X\n JZ L1\n RET S\nL1: ADD #1\n JC L2\n RET S\nL2: INC M+\n RET S', False),
    ('round a loop', 'LDA X\nL1: SUB #1\n JNZ L1\n RET S', True),
    ('round a loop that uses it', 'LDA X\nL1: SUB #1\n JNZ L1\n LMH M+\n RET S', False),
    ('another name for a label', 'LDA X\n JMP ALSO\n RET S\nL1: STA M+\n RET S\nALSO = L1', False),
    ('a jump to a number cannot be followed', 'LDA X\n JMP 0\n RET S', False),
    ('it is no register', 'LDA Y\n RET S', False),
    ('asked for the register', 'LDA X+\n LMP\n RET S', True),
    ('asked for the cell', 'LDA X=\n RET S', False),
    ('LMPD JNZ is no jump away', 'LDA X\n LML A,#7\n LMPD JNZ\n RET S', True),
]


def forms():
    for what, lines, register in FORMS:
        first = lines.split()[0]
        source = 'X = 3\nY = $30\nR_S = $40\nR_T = $42\nS: ' + lines + '\nT: RET T\n'
        out = assemble(source)
        want = reg(first, 3) if register else {'LDA': at('op cell').first, 'XOR': at('op cell').first + 3, 'STA': at('STA cell').first}[first]
        if out.rom[0] != want:
            fail(f'{what}: ${out.rom[0]:02X}, not ${want:02X}')
        said = any('uses MAR' in text or 'cannot tell' in text for _, _, text, _ in out.listing)
        if said != (not register and 'X' in lines and '=' not in lines.split('\n')[0]):
            fail(f'{what}: the listing should say why the long form stayed, and only then')
    # the others leave MAR in one place in both forms: short, whatever follows, if the register has that form
    store, both = at('STA M+').first, ' {}\n STA M+\n'
    out = assemble('X = 3\nI = 11\nS:' + ''.join(both.format(x) for x in (
        'INC X', 'INC I', 'ADDS X', 'ADDS I', 'LML X,#7', 'LML I,#7', 'LDM X\n STI #9', 'LDM I\n STI #9', 'ADCS X', 'ADCS I', 'LML X', 'LML I', 'POP X', 'POP I', 'STA (X)', 'STA (I)')) + 'E: JMP E\n')
    cell, opS = lambda w, n, f=0: [at(w).first + f, n], at('opS cell').first - 2
    want = [[reg('INC', 3)], [reg('INC', 11)], [reg('ADDS', 3)], [reg('ADDS', 11)], [reg('LML', 3, ',#p'), 7], [reg('LML', 11, ',#p'), 7],
            [reg('STC', 3, ',#n'), 9], cell('STC cell,#n', 11) + [9], [reg('ADCS', 3)], [opS + 5, 11], cell('LML cell', 3), [reg('LML', 11)],
            cell('POP cell', 3), [reg('POP', 11)], cell('STA (cell)', 3), [at('STA (i)').first + 3]]
    want = [byte for one in want for byte in one + [store]]
    if out.rom[:len(want)] != want:
        fail(f'the other instructions on registers: {bytes(out.rom).hex(" ")}, not {bytes(want).hex(" ")}')
    # PUSH, of an index register and of a cell
    out = assemble('X = 11\nY = $30\nS: PUSH X\n PUSH Y\nE: JMP E\n')
    want = [at('STA (i)').first + 3, reg('INC', 11), at('STA (cell)').first, 0x30, at('INC cell').first, 0x30]
    if out.rom[:len(want)] != want:
        fail(f'PUSH: {bytes(out.rom).hex(" ")}')
    print(f'forms: {len(FORMS) + 2} programs')


def jumps():
    """A jump whose own second byte is the first of a page is short to that page, and to no other."""
    short, long_ = at('Jcc label (short)').first, at('Jcc label').first
    for before, to, want in ((254, 'L1', long_), (255, 'L1', short), (253, 'L1', long_), (253, 'L0', short), (255, 'L0', long_), (254, 'L0', short)):
        out = assemble('L0: INM\n' + ' INM\n' * (before - 1) + f' JMP {to}\n' + ' ORG $0110\nL1: JMP L1\n')
        if out.rom[before] != want:
            fail(f'a jump at ${before:04X} to {to}: ${out.rom[before]:02X}, not ${want:02X}')
    # 52 jumps to the 52 bytes after them. All long, every target is just over the page's end, and so they
    # would stay long. All short, the last target is the page's last byte. Only the second is any good
    out = assemble('S:\n' + ' INM\n' * 100 + ''.join(f' JZ L{i}\n' for i in range(52)) + ''.join(f'L{i}: INM\n' for i in range(52)) + 'E: JMP E\n')
    n = sum(1 for _, code, text, _ in out.listing if text.startswith(' JZ') and len(code) == 2)
    if n != 52:
        fail(f'{n} of 52 jumps are short')
    out = assemble('S: JMP S=\n JMP S\n')
    if out.rom != [long_, 0, 0, short, 0]:
        fail(f'a jump that asked to be long: {bytes(out.rom).hex(" ")}')
    # A twin in the jump's own page is where the jump goes, and otherwise the label itself.
    pair = 'TWINS T,T1\n JMP L\n ORG $0110\nT: INM\n JMP T\n'
    jump, twin = 'L: JZ T\n JMP L\n', 'T1: INM\n JMP T1\n'
    for name, start, source, want in (
            ('in its page', 0x200, pair + ' ORG $0200\n' + jump + ' ORG $0212\n' + twin, [short + 2, 0x12]),
            ('in another page', 0x300, pair + ' ORG $0212\n' + twin + ' ORG $0300\n' + jump, [long_ + 2, 0x01, 0x10])):
        got = assemble(source).rom[start:start + len(want)]
        if got != want:
            fail(f'a jump to a label that has a twin {name}: {bytes(got).hex(" ")}')
    print('jumps: 10 programs')


SHARE = [                           # (what, the lines, do P and Q share?). P and Q are called one after the other
    ('one after the other', 'P: RET P\nQ: RET Q', True),
    ('P calls Q', 'P: CALL Q\n RET P\nQ: RET Q', False),
    ('P calls T, which calls Q', 'P: CALL T\n RET P\nT: CALL Q\n RET T\nQ: RET Q', False),
    ('P goes on to Q for good, and never returns', 'P: JZ P1\n RET P\nP1: CALL Q,MAIN\nQ: RET Q', True),
    ('Q comes back to where P returns', 'P: CALL Q,P1\nP1: RET P\nQ: RET Q', False),
    ('by its other entrance', 'P: CALL Q/Q2\n RET P\nQ: INM\nQ2: RET Q', False),
    ('P jumps into T, which calls Q and jumps back', 'P: JMP T\nP1: RET P\nT: CALL Q\n JMP P1\nQ: RET Q', False),
    ('Q jumps out into the rest of P', 'P: CALL T\nP1: CALL Q\nP2: RET P\nT: JMP P1\nQ: RET Q', False),
    ('P goes by DISP to a place that calls Q and goes back to P', 'P: STI #@H\n DISP\nP1: RET P\nQ: RET Q\n PLACE\nH: CALL Q,P1', False),
    ('the same, and a macro makes the place of its operand', ' MACRO TO\n STI #@\\1\n ENDM\nP: TO H\n DISP\nP1: RET P\nQ: RET Q\n PLACE\nH: CALL Q,P1', False),
    ('the same, and WAYS says that this DISP goes there', 'P: STI #@H\n WAYS H\n DISP\nP1: RET P\nQ: RET Q\n PLACE\nH: CALL Q,P1', False),
    ('the same, and WAYS says that it goes somewhere else', 'P: STI #@H\n STI #@G\n WAYS G\n DISP\nP1: RET P\nQ: RET Q\n PLACE\nH: CALL Q,P1\n PLACE\nG: JMP P1', True),
    ('P jumps to a number: it cannot be told', 'P: JZ 0\n CALL T\n RET P\nT: RET T\nQ: RET Q', False),
    ('P calls T, and T does so', 'P: CALL T\n RET P\nT: JZ 0\n RET T\nQ: RET Q', False),
    ('two that never return', 'P: CALL Q,P\nQ: RET Q', True),
]


def share():
    for what, lines, want in SHARE:
        out = assemble(f'RETURNS $40,$47\nMAIN: CALL P\n CALL Q\n JMP MAIN\n{lines}\n'.replace('RETURNS', ' RETURNS'))
        got = out.symbols.get('R_P') == out.symbols['R_Q']
        if got != want:
            fail(f'{what}: P and Q {"share" if got else "do not share"}')
    for lines, want in (('P: CALL Q\n RET P\nQ: JZ Q1\n CALL P\nQ1: RET Q', 'only one way back'), ('P: CALL A1\n RET P\nA1: CALL A2\n RET A1\nA2: CALL Q\n RET A2\nQ: RET Q', 'too few')):
        try:
            assemble(f' RETURNS $40,$45\nMAIN: CALL P\n CALL Q\n JMP MAIN\n{lines}\n')
            fail(f'{lines!r} was taken')
        except SystemExit as stop:
            if want not in str(stop):
                fail(f'{lines!r}: {stop}')
    print(f'share: {len(SHARE) + 2} programs')


STOPS = [('LDAS X', 'no LDAS'), ('ANDS X', 'no ANDS'), ('JMP A', 'goes to a label'), ('JMP M+', 'goes to a label'), ('JZ M+', 'goes to a label'),
         ('JMP (X)', 'goes to a label'), ('LMH X', 'no such instruction'), ('LDA (X)', 'no such instruction'), ('LDA Y+', 'not a register'),
         ('STC $F8,#1', 'UART'), ('LDM $FB\n STI #3', 'UART'), ('INC $F9', 'UART'), ('ADDS $F8', 'UART'), ('LDA', 'operand'), ('NOP', 'unknown'),
         ('LDA #256', 'does not fit'), ('JMP NOWHERE', 'unknown name'), ('STA #5', 'no such instruction'), ('INC A', 'no such instruction'),
         ('POP M+', 'no such instruction'), ('JMP E\n ORG $2000\nF: JMP F\n PLACE\nH: INM', 'lower 8K'),
         ('INM\n WAYS E\n INM', 'just before a DISP'), ('RET NOBODY', 'unknown name'),
         ('LMPD JZ', 'LMPD JNZ or LMPD JNC'), ('NXA X', 'a register from $08'), ('NXD Y', 'a register from $08'), ('NXA', 'needs an operand')]


def prefixes():
    """PREFIX, PLACE with two bytes, and OTHERS: each code after a prefix has its own place, and a code with no PLACE goes to OTHERS'."""
    source = (' PREFIX $CB,$27\n PLACE $00\nS: JMP S\n PLACE $CB,$3F\nA: INM\n JMP S\n PLACE $CB,$40\nB: JMP S\n OTHERS $CB,$38,$41,NONE\n LOOSE\nNONE: JMP S\n')
    out = assemble(source)
    for name, want in (('A', 0x203F), ('B', 0x2740)):
        if out.symbols[name] != want:
            fail(f'the place of {name} is ${out.symbols[name]:04X}, not ${want:04X}')
    none = out.symbols['NONE']
    for code in [*range(0x38, 0x3F), 0x41]:
        place = ((code & 7) ^ 0x27) << 8 | code
        if list(out.rom[place:place + 3]) != [at('Jcc label').first, none >> 8, none & 255]:
            fail(f'the code ${code:02X} after $CB, which has no PLACE, does not go to NONE')
    for text, want in ((' PLACE $CB,$01\n JMP S\n', 'PREFIX'),):
        try:
            assemble(' PLACE $00\nS: JMP S\n' + text)
            fail(f'{text!r} was taken with no PREFIX')
        except SystemExit as stop:
            if want not in str(stop):
                fail(f'{text!r}: {stop}')
    print('prefixes: the places of the codes after a prefix')


def places():
    """Two layouts that must be taken, and one that must not: a place that is past 8K only until the LOOSE pieces before it are
    moved, and a place right after ORG, whose unused bytes are no instruction that runs on."""
    loose = ''.join(f' LOOSE\nL{i}:\n' + ' INM\n' * 200 + ' JMP S\n' for i in range(45))
    for what, source in (('45 LOOSE pieces before two places', 'S: JMP S\n' + loose + ' PLACE\nG: JMP S\n PLACE\nH: JMP S\n'), ('a place after ORG', 'S: JMP S\n ORG $0100\n PLACE\nH: JMP S\n')):
        try:
            h = assemble(source).symbols['H']
            if h >= 0x2000 or h >> 8 != h & 31:
                fail(f'{what}: it is at ${h:04X}')
        except SystemExit as stop:
            fail(f'{what}: {stop}')
    try:
        assemble('S: JMP S\n INM\n' + ' INM\n' * 9000 + ' JMP S\n LOOSE\nL: JMP S\n PLACE\nH: JMP S\n')
        fail('a place past 8K was taken')
    except SystemExit as stop:
        if 'lower 8K' not in str(stop):
            fail(f'a place past 8K: {stop}')
    print('places: 3 programs')


def macros():
    """A macro that has labels, a PLACE and a LOOSE among its lines, and one that uses it: the bytes are those of the same lines
    written out by hand."""
    macro = ' MACRO ONE\n PLACE\nP\\1: JZ Q\\1\n JMP S\n LOOSE\nQ\\1: \\2\n JMP S\n ENDM\n MACRO TWO\n ONE \\1,\\2\n ENDM\n'
    by_hand = ''.join(f' PLACE\nP{n}: JZ Q{n}\n JMP S\n LOOSE\nQ{n}: {op}\n JMP S\n' for n, op in ((1, 'INM'), (2, 'LDA #5')))
    if assemble(macro + 'S: JMP S\n ONE 1,INM\n TWO 2,LDA #5\n').rom != assemble('S: JMP S\n' + by_hand).rom:
        fail('a macro with places in it is not its lines written out')
    print('macros: 2 written out')


def pairs():
    """--pairs: LMP with a DISP or LDA M+ behind it. Not where something can jump between the two, and not for a condition that LMPD has not."""
    for lines, want in (('LMP\n LDA M+', ['LMPA']), ('LMP\nL: LDA M+', []), ('LMP\n DISP JNZ', ['LMPD JNZ']), ('LMP\n DISP JNC', ['LMPD JNC']), ('LMP\n DISP JZ', []),
                        ('LMP\n LDA X', []), (' MACRO TWO\n LMP\n LDA M+\n ENDM\n TWO', ['LMPA']), ('LMPA\n LMPD JNZ', [])):
        got = [one for _, one in assemble(f'X = 3\nS: LDM X\n {lines}\nE: JMP E\n').two_in_one()]
        if got != want:
            fail(f'{lines!r}: {got}, not {want}')
    print('pairs: 8 programs')


def stops():
    for line, want in STOPS:
        try:
            assemble(f'X = 3\nY = $30\nS: {line}\nE: JMP E\n')
        except SystemExit as stop:
            if want not in str(stop):
                fail(f'{line!r}: it stopped, but it said {str(stop)!r}')
        else:
            fail(f'{line!r} was taken')
    print(f'stops: {len(STOPS)} lines refused')


if __name__ == '__main__':
    codes()
    forms()
    jumps()
    share()
    places()
    prefixes()
    macros()
    pairs()
    stops()
    print('PASS' if not fails else f'{fails} FAILED')
    sys.exit(bool(fails))
