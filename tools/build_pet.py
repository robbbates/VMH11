#!/usr/bin/env python3
"""Build what the PET in ROM bank 11 has on the card: software/pet/files/PET.SYS and PETOURS.ROM, and the programs beside them.

    python3 tools/build_pet.py files            both, from their sources, and the programs
    python3 tools/build_pet.py card CARD.IMG    an SD card with all of them

PET.SYS is what makes the 6502 a PET: system.asm. PETOURS.ROM is the PET's own 16K, for him who has not got Commodore's: Microsoft's BASIC, from
the same source of theirs as the Apple 1's and the KIM-1's, and a kernal written new: kernal.asm.
banks/computers/6502/software/pet/README.md says where the programs come from."""
import os
import re
import sys

import asm65
import card as cardfile
import macro10
import places

FOLDER = places.PET
FILES = os.path.join(FOLDER, 'files')
PROGRAMS = os.path.join(FOLDER, 'programs')      # the sources of those that are ours
SYSTEM, SYSTEM_END = 0x9800, 0xB000     # what pet.asm loads: it has the same two numbers
FILL = 0xAA                             # what stands where nothing is

# Microsoft made this source for the PET too: that is REALIO=3, with BASIC in ROM from $C000. What is different here: (what is in the source, what
# is there instead)
BASIC = [
    ('\nREALIO=4\t', '\nREALIO=3\t'),
    ('\nLNGERR==0\t', '\nLNGERR==1\t'),       # errors in words, which a PET had and the others had no room for
    # no line feed behind a CR. On the screen it is nothing, and in a file the next INPUT# would find it
    ('''	JSR	OUTDO
	LDAI	10
	JSR	OUTDO
CRFIN:
''', '''	JSR	OUTDO
CRFIN:
'''),
    # it says whose it is, and that it is not Commodore's: those ROMs say *** COMMODORE BASIC 4.0 ***
    ('DT"### COMMODORE BASIC ###"', 'DT"*** MICROSOFT BASIC OF 1978 ***"'),
]
SHARED = ('INIT READY CURLIN CHRGOT CHKCOM GETBYT FRMEVL FRMNUM FRESTR GETADR INDEX CHANNL STKINI ERR ERRFIN FINI LNKPRG STXTPT RESTOR NEWSTT '
          'TXTTAB VARTAB LINNUM STROUT REDDY').split()


def read(name):
    return open(os.path.join(FOLDER, name)).read()


def assembled(text, names=None):
    """({address: byte}, names) of a 6502 source. Two pieces on one byte are an error."""
    a = asm65.Assembler(text, names)
    a.run()
    seen = {}
    for at, data, line in a.listing:
        for i in range(len(data)):
            if at + i in seen:
                raise SystemExit(f'${at + i:04X} is used twice: {seen[at + i].strip()!r} and {line.strip()!r}')
            seen[at + i] = line
    return a.mem, a.names


def system():
    """PET.SYS, and the names in it."""
    mem, names = assembled(read('system.asm'))
    return bytes(mem.get(x, 0) for x in range(SYSTEM, SYSTEM_END)), names


def basic():
    """{address: byte} from $C000 on, and the names."""
    text = open(os.path.join(places.APPLE1, 'basic', 'm6502.asm'), encoding='latin-1', newline='').read().replace('\r\n', '\n')
    for there, new in BASIC:
        assert text.count(there) == 1, there
        text = text.replace(there, new)
    a = macro10.assemble(text)
    return {x: b for x, b in a.mem.items() if 0xC000 <= x < a.names['LASTWR']}, a.names


def ours():
    """PETOURS.ROM: $C000 to $FFFF. Page $FE stays empty, for that is VMH11's own, and so does $E8, where the PET's chips are."""
    mem, names = basic()
    shared = {name: names[name] for name in SHARED}
    shared['STOPB'] = names['STOP']
    kernal, more = assembled(read('kernal.asm'), shared)
    both = set(mem) & set(kernal)
    if both: raise SystemExit(f'BASIC and the kernal are both at ${min(both):04X}')
    mem.update(kernal)
    for x in mem:
        if x >> 8 in (0xE8, 0xFE): raise SystemExit(f'${x:04X} is not free')
    return bytes(mem.get(x, FILL) for x in range(0xC000, 0x10000)), {**names, **more}


def words():
    """BASIC's words, in the order of their numbers: the first is $80. They stand in the ROM, and the last character of each has bit 7 on."""
    mem, names = basic()
    out, word, x = [], '', names['RESLST']
    while mem[x]:
        word += chr(mem[x] & 127)
        if mem[x] >> 7: out, word = out + [word], ''
        x += 1
    return out


def prg(text, at=0x0401):
    """A program in BASIC as SAVE writes it: where it goes, and then its lines. Words are one byte each, but not in quotes, DATA and REM."""
    table = words()
    out = b''
    for line in text.splitlines():
        number, rest = re.match(r'(\d+) *(.*)', line).groups()
        code, i, quoted, asis = bytearray(), 0, False, ''
        while i < len(rest):
            c = rest[i]
            word = None
            if not quoted and asis != 'REM' and not (asis and c != ':'):
                asis = ''
                word = 'PRINT' if c == '?' else next((w for w in table if rest.startswith(w, i)), None)
            if word:
                code.append(0x80 + table.index(word))
                i += 1 if c == '?' else len(word)
                if word in ('REM', 'DATA'): asis = word
                continue
            if c == '"': quoted = not quoted
            code.append(ord(c))
            i += 1
        body = int(number).to_bytes(2, 'little') + bytes(code) + b'\0'
        out += (at + len(out) + 2 + len(body)).to_bytes(2, 'little') + body
    return at.to_bytes(2, 'little') + out + b'\0\0'


def machine_code(text):
    """A program in the 6502's own code, as a .PRG."""
    mem, _ = assembled(text)
    first = min(mem)
    return first.to_bytes(2, 'little') + bytes(mem.get(x, 0) for x in range(first, max(mem) + 1))


def made():
    """All files: the computer, the programs in programs/, and petfall, which is somebody else's and comes ready: see README.md there."""
    out = {'PET.SYS': system()[0], 'PETOURS.ROM': ours()[0], 'PETFALL.PRG': open(os.path.join(FOLDER, 'petfall', 'PETFALL.PRG'), 'rb').read()}
    for name in sorted(os.listdir(PROGRAMS)):
        stem, ending = os.path.splitext(name)
        out[stem + '.PRG'] = (prg if ending == '.BAS' else machine_code)(open(os.path.join(PROGRAMS, name)).read())
    return out


def files():
    """What goes on the card: {name: bytes}."""
    return {name: open(os.path.join(FILES, name), 'rb').read() for name in sorted(os.listdir(FILES))}


def new_card(more=None):
    card = cardfile.Card()
    card.format()
    for name, data in {**files(), **(more or {})}.items():
        card.write(name.encode(), data, 'PET')
    return card


def main(args):
    if args[:1] == ['files']:
        for name, data in made().items():
            open(os.path.join(FILES, name), 'wb').write(data)
        end = max(x for x in assembled(read('system.asm'))[0])
        print(f'PET.SYS: up to ${end:04X} of $AFFF. PETOURS.ROM: 16K. And ' + ', '.join(n for n in made() if n.endswith('.PRG')))
    elif args[:1] == ['card'] and len(args) == 2:
        new_card().save(args[1])
        print(f'{args[1]}: {", ".join(files())}')
    else:
        raise SystemExit(__doc__)


if __name__ == '__main__':
    main(sys.argv[1:])
