#!/usr/bin/env python3
"""Build what ROM bank 12, the KIM-1, needs beside its own source.

    python3 tools/build_kim1.py rom             the 6502 code that the ROM puts into RAM: software/monitor.bin and extra.bin
    python3 tools/build_kim1.py basic           files/09BASIC.PTP, from the Microsoft source that the Apple 1 has too
    python3 tools/build_kim1.py card CARD.IMG   an SD card with the games, and Microsoft BASIC

banks/computers/kim1/software/README.md says where the programs come from."""
import os
import sys

import asm65
import card as cardfile
import macro10
import places

FOLDER = places.KIM1
FILES = os.path.join(FOLDER, 'files')      # the games, as paper tapes, and BASIC
STOP = 0xE3                         # what the monitor's unused bytes are: a code that stops, and shows where. (And
                                    #   tools/asm.py stores a row of them in fewer bytes than a row of zeros)


def read(name):
    return open(os.path.join(FOLDER, name)).read()


def monitor():
    """The two pieces of 6502 code, {name: bytes}, and the names in them."""
    text = read('monitor.asm') + read('extra.asm')
    a = asm65.Assembler(text)
    a.run()
    seen = {}
    for at, data, line in a.listing:                    # two routines on one byte would be a disaster that nobody sees
        for i in range(len(data)):
            if at + i in seen:
                raise SystemExit(f'${at + i:04X} is used twice: {seen[at + i].strip()!r} and {line.strip()!r}')
            seen[at + i] = line
    row = lambda first, last: bytes(a.mem.get(x, STOP) for x in range(first, last))
    extra = max(x for x in a.mem if x < 0x1800) + 1
    if extra > a.names['DEVICE']:
        raise SystemExit(f'extra.asm goes up to ${extra:04X}, and its cells start at ${a.names["DEVICE"]:04X}')
    return {'extra.bin': row(0x1400, extra), 'monitor.bin': row(0x1800, 0x2000)}, a.names, a.mem


# Microsoft's BASIC is assembled from the same source of theirs as the Apple 1's (tools/build_apple1.py says more of it), and
# this time for a machine that they made it for: REALIO=1 is the KIM-1. ROMSW=0 is the one that came on a tape. What is
# different here: (what is in the source, what is there instead)
BASIC = [
    ('\nREALIO=4\t', '\nREALIO=1\t'),
    ('\nROMSW==1\t', '\nROMSW==0\t'),
    ('	RORSW==0\n	CZGETL=^O17132>', '	RORSW==1			;THE FIRST 6502S HAD NO ROR. THIS ONE HAS\n	CZGETL=^O17132>'),
    # Backspace and Delete are the _ that BASIC takes for them
    ('''	JSR	^O17132>	;1E5A FOR MOS TECH.
''', '''	JSR	^O17132			;1E5A FOR MOS TECH.
	CMPI	8
	BEQ	INCHDL
	CMPI	127
	BNE	INCRTS
INCHDL: LDAI	"_"
	JSR	OUTDO
	RTS>
'''),
    # all of the memory is RAM, up to page $FE, which is the machine's own. To look for its end would be to write there
    ('''	TAY			;NULL INPUT?
	BNE	USEDE9>		;NO.
''', '''	TAY			;NULL INPUT?
	BNE	USEDE9>		;NO.
	LDWDI	65024
	STWD	LINNUM
	JMP	USEDEC
'''),
    # where programs start: the source as it was released sets that only for a BASIC in ROM, though X and Y have it here too
    ('''	LDXYI	RAMLOC
	STXY	TXTTAB>
''', '''	LDXYI	RAMLOC
	STXY	TXTTAB>
	STXY	TXTTAB
'''),
    # SAVE 12 and LOAD 12: the file on the card that starts with 12. Without a number it is FE, as Microsoft has it
    ('''SAVE:	TSX			;SAVE STACK POINTER
''', '''CRDNUM: BNE	CRDNU1
	LDAI	254
	RTS
CRDNU1: JSR	GETBYT			;THE TWO FIGURES AS THEY ARE TYPED: 12 IS HEX 12
	TXA
	BEQ	CRDNU3
	CMPI	100
	BCS	CRDNU3
	LDXI	255
	SEC
CRDNU2: INX
	SBCI	10
	BCS	CRDNU2
	ADCI	10
	STA	CHARAC
	TXA
	ASL	A,
	ASL	A,
	ASL	A,
	ASL	A,
	ORA	CHARAC
	RTS
CRDNU3: JMP	FCERR
SAVE:	JSR	CRDNUM
	STA	^O13771
	TSX			;SAVE STACK POINTER
'''),
    ('''	LDAI	254		;MAKE ID BYTE EQUAL TO FF HEX
	STA	^O13771		;STORE INTO KIM ID
''', ''),
    ('''LOAD:	LDWD	TXTTAB		;START DUMPING IN AT TXTTAB
	STWD	^O13765		;SETUP SAL,SAH
''', '''LOAD:	JSR	CRDNUM		;NUMBER FF LOADS THE FILE OF EAL TO SAL: PROGRAMS DO NOT ALWAYS START IN ONE PLACE
	STA	^O13767
	LDAI	0		;NOTHING IS LOADED YET
	STA	^O13756
	LDWD	TXTTAB		;START DUMPING IN AT TXTTAB
	STWD	^O13765		;SETUP SAL,SAH
'''),
    ('''GLOAD:	DT"LOADED"
''', '''GLOAD:	DT"LOADED"
	ACRLF
'''),
    ('''	LDWDI	GLOAD		;TELL HIM IT WORKED
''', '''	LDA	^O13756		;DID IT WORK?
	BNE	RTLOA1
	JMP	READY
RTLOA1: LDWDI	GLOAD		;TELL HIM IT WORKED
'''),
]


def basic():
    '''{address: byte}, and the assembler'''
    text = open(os.path.join(places.APPLE1, 'basic', 'm6502.asm'), encoding='latin-1', newline='').read().replace('\r\n', '\n')
    for there, new in BASIC:
        assert text.count(there) == 1, there
        text = text.replace(there, new)
    a = macro10.assemble(text)
    out = {x: a.mem[x] for x in range(3)}               # JMP INIT. A tape that is loaded leaves address 0 on show: so GO starts it
    out.update({x: a.mem.get(x, 0) for x in range(0x2000, a.names['LASTWR'])})
    return out, a


def ptp(mem):
    '''{address: byte} as a paper tape, 24 bytes to a line'''
    lines, places_ = [], sorted(mem)
    while places_:
        n = 1
        while n < 24 and n < len(places_) and places_[n] == places_[0] + n: n += 1
        lines.append(bytes([n, places_[0] >> 8, places_[0] & 255]) + bytes(mem[x] for x in places_[:n]))
        places_ = places_[n:]
    lines.append(bytes([0, len(lines) >> 8, len(lines) & 255]))
    return ''.join(f';{b.hex().upper()}{sum(b):04X}\r\n' for b in lines).encode()


def files():
    """What goes on the card: {name: bytes}."""
    return {name: open(os.path.join(FILES, name), 'rb').read() for name in sorted(os.listdir(FILES)) if name.endswith('.PTP')}


def tape(data):
    """The bytes of a paper tape: {address: byte}. A line is a ; and then how many bytes, where to, the bytes, and their sum."""
    out = {}
    for line in data.decode('latin-1').split():
        if not line.startswith(';'): continue
        b = bytes.fromhex(line[1:])
        n = b[0]
        if not n: break
        if len(b) != n + 5 or sum(b[:-2]) & 0xFFFF != b[-2] << 8 | b[-1]: raise SystemExit(f'a wrong line: {line}')
        for i in range(n): out[(b[1] << 8 | b[2]) + i] = b[3 + i]
    return out


def new_card(more=None):
    card = cardfile.Card()
    card.format()
    for name, data in {**files(), **(more or {})}.items():
        card.write(name.encode(), data)
    return card


def main(args):
    if args[:1] == ['rom']:
        made, _, mem = monitor()
        for name, data in made.items():
            open(os.path.join(FOLDER, name), 'wb').write(data)
        print(f'the monitor: {sum(0x1800 <= x for x in mem)} bytes of 2048, and extra.asm {len(made["extra.bin"])}')
    elif args[:1] == ['basic']:
        mem, _ = basic()
        open(os.path.join(FILES, '09BASIC.PTP'), 'wb').write(ptp(mem))
        print(f'BASIC: $2000 to ${max(mem):04X}, {len(mem) - 3:,} bytes')
    elif args[:1] == ['card'] and len(args) == 2:
        open(args[1], 'wb').write(new_card().image())
        print(f'{args[1]}: {", ".join(files())}')
    else:
        raise SystemExit(__doc__)


if __name__ == '__main__':
    main(sys.argv[1:])
