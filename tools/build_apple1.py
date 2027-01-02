#!/usr/bin/env python3
"""Make the 6502 programs of the Apple 1 in ROM bank 11, from their sources. The files that it names are in
banks/computers/6502/software/apple1/.

    python3 tools/build_apple1.py rom                   monitor.bin and card.bin, which 6502.asm takes in
    python3 tools/build_apple1.py basic                 files/BASIC.A1, from basic/m6502.asm
    python3 tools/build_apple1.py b8s --clone ../B8Script    files/B8SCRIPT.A1, from B8Script's own source
    python3 tools/build_apple1.py chess                 files/CHESS.A1, from chess/Microchess6502.txt
    python3 tools/build_apple1.py games                 the games by other people, from games/. It needs cc65 and xa
    python3 tools/build_apple1.py card CARD.IMG         a card with everything in files/ on it

BASIC is Microsoft's own source of 1978, as they released it in 2025 under the MIT licence (basic/LICENSE).
That file is kept as it came. What an Apple 1 needs different is in EDITS below, and nothing else goes in: no
byte here comes from anybody else's version. tools/macro10.py assembles it.

B8Script is assembled from its source with other values for some of its EQU lines, and a page of our own in
front (b8front.asm). Nothing in its repository is changed.

Microchess is Peter Jennings's, from his own page, and that file is kept as it came too (chess/LICENSE). Only its
keyboard and its screen are other ones here: CHESS and CONSOLE below.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import card as cardfile                                 # noqa: E402
import macro10                                          # noqa: E402
from asm65 import assemble                              # noqa: E402
import places                                             # noqa: E402

A1 = places.APPLE1
FILES = os.path.join(A1, 'files')
TOP = 0xC000                    # BASIC ends just below this, where the card's code has its page before it

# What stands there for the machines whose LOAD and SAVE have no address: not for ours
CHANGED = [
    ('IFN	REALIO-4,<\n\tADR(511)\t\t;ADDRESS OF LOAD\n\tADR(511)>>>>',
     'IFN	REALIO-4,<\nIFN	REALIO-6,<\n\tADR(511)\t\t;ADDRESS OF LOAD\n\tADR(511)>>>>>'),
]
# (what is in Microsoft's source, what goes after it). REALIO says which computer it is for: 0 to 5 are theirs
EDITS = [
    ('\tOUTCH=^O176755\n\tCZGETL=^O176414\n\tLINLEN==40\n\tBUFLEN==240\n\tRORSW==1\n\tSTKEND=507>\n', '''\
IFE	REALIO-6,<			;AN APPLE 1
	NULCMD==0
	DISKO==1			;THE WORDS LOAD AND SAVE
	BUFPAG==2			;THE LINE THAT IS TYPED IS IN PAGE 2
	BUF=BUFPAG*256
	BUFLEN==240
	STKEND=507
	RAMLOC=768			;PROGRAMS START IN PAGE 3
	CRDSAV=^O140406			;C106: THE CARD'S CODE
	CRDLOD=^O140411			;C109
	CRDLIN=^O140414			;C10C
	CRDFRM=^O140416			;C10E
	CRDTO=^O140420			;C110
	CRDEND=^O140422			;C112
	CRDHED=^O140424			;C114
	OUTEXT=^O177757>		;FFEF: THE MONITOR PRINTS [A]
'''),
    ('IFE	REALIO-4,<ORG	80>	;ROOM FOR APPLE PAGE 0 STUFF.\n', '''\
IFE	REALIO-6,<ORG	44>		;THE MONITOR HAS 24 TO 2B, SO THAT 0R COMES BACK FROM IT
'''),
    # a key: Backspace and Delete come from the keyboard as the _ that BASIC takes for them
    ('''IFE	REALIO-4,<
	JSR	CQINCH		;FD0C FOR APPLE COMPUTER.
	ANDI	127>
''', '''\
IFE	REALIO-6,<
	JSR	CZGETL
	CMPI	13			;CRDO WILL SEND THIS ONE
	BEQ	INCRTS
	JSR	OUTEXT>			;THE KEYBOARD DOES NOT ECHO
'''),
    # Ctrl-C while a program runs. Another key is kept for the next INPUT or GET: the last one, if there are more
    ('''ISCCAP: JSR	INCHR
	CMPI	^O203>
''', '''\
IFE	REALIO-6,<
CZGETL: LDA	KEYHLD			;WAIT FOR A KEY
	BNE	CZGOT
CZWAIT: LDA	^O150021		;D011
	BPL	CZWAIT
	LDA	^O150020		;D010
	ANDI	127
	CMPI	10			;A LINE FEED AFTER A CR IS NOT FOR US
	BEQ	CZWAIT
	RTS
CZGOT:	PHA
	LDAI	0
	STA	KEYHLD
	PLA
	RTS
KEYHLD: 0
OUTCH:	CMPI	10			;THE MONITOR MAKES CR LF OF A CR
	BEQ	OUTCHR
	JMP	OUTEXT
OUTCHR: RTS
ISCNTC: LDA	^O150021
	BPL	OUTCHR
	LDA	^O150020
	ANDI	127
	CMPI	3
	BEQ	STOP
	STA	KEYHLD
	RTS>
'''),
    # LOAD "NAME" and SAVE "NAME"
    ('''PROGIO: LDWD	TXTTAB
	STWD	^O74
	LDWD	VARTAB
	STWD	^O76
	RTS>
''', '''\
IFE	REALIO-6,<
CRDNAM: JSR	FRMEVL			;THE NAME, TO WHERE THE CARD'S CODE WANTS IT
	JSR	FRESTR
	TAY
	BEQ	CRDSN
	CMPI	13
	BCS	CRDSN
	LDA	CRDLIN
	STA	INDEX2
	LDA	CRDLIN+1
	STA	INDEX2+1
	LDAI	13
	STADY	INDEX2
CRDNM1: DEY
	LDADY	INDEX
	STADY	INDEX2
	TYA
	BNE	CRDNM1
CRDRTS: RTS
CRDSN:	JMP	SNERR
SAVE:	JSR	CRDNAM
	LDWD	TXTTAB
	STWD	CRDFRM
	LDXY	VARTAB			;UP TO THE BYTE BEFORE [VARTAB]
	TXA
	BNE	SAVE1
	DEY
SAVE1:	DEX
	STXY	CRDTO
	JMP	CRDSAV
LOAD:	JSR	CRDNAM
	JSR	CRDLOD
	BCS	CRDRTS			;IT HAS SAID WHY
	LDWD	CRDHED			;IS IT A PROGRAM OF OURS?
	CMP	TXTTAB
	BNE	LODBAD
	CPY	TXTTAB+1
	BNE	LODBAD
	LDWD	CRDEND
	STWD	INDEX2
	LDYI	0
	LDADY	INDEX2
	STA	VARTAB
	INY
	LDADY	INDEX2
	STA	VARTAB+1
	LDWDI	LODTXT
	JSR	STROUT
	JMP	FINI
LODBAD: LDWDI	LODBTX
	JSR	STROUT
	JMP	READY
LODTXT: ACRLF
	DT"LOADED"
	ACRLF
	0
LODBTX: ACRLF
	DT"NOT A BASIC PROGRAM"
	0>
'''),
    # all of the memory is RAM, so looking for its end would go through BASIC and everything else. It ends where BASIC starts
    ('''	TAY			;NULL INPUT?
	BNE	USEDE9>		;NO.
''', '''\
IFE	REALIO-6,<
	LDWDI	ROMLOC
	STWD	LINNUM
	JMP	USEDEC>
'''),
    ('IFE	REALIO-4,<DT"APPLE BASIC V1.1">\n', 'IFE	REALIO-6,<DT"BASIC V1.1 FOR AN APPLE 1">\n'),
]


def basic():
    """(the address of the first byte, the bytes, the assembler)"""
    text = open(os.path.join(A1, 'basic', 'm6502.asm'), encoding='latin-1', newline='').read().replace('\r\n', '\n')
    assert text.count('\nREALIO=4\t') == 1
    text = text.replace('\nREALIO=4\t', '\nREALIO=6\t')
    for there, new in CHANGED + [(there, there + more) for there, more in EDITS]:
        assert text.count(there) == 1, there
        text = text.replace(there, new)
    first = 0x9000
    for _ in range(3):                                  # its place comes from its length: it ends just below TOP
        a = macro10.assemble(text.replace('\tCRDSAV=', f'\tROMLOC={first}\n\tCRDSAV='))
        last = a.names['LASTWR'] - 1
        start = (TOP - (last - first + 1)) & 0xFF00
        if start == first: break
        first = start
    return first, bytes(a.mem.get(x, 0) for x in range(first, last + 1)), a


def basic_file():
    first, data, a = basic()
    start = a.names['INIT']
    out = bytes((first & 255, first >> 8, start & 255, start >> 8)) + data
    save('BASIC.A1', out)
    print(f'BASIC: ${first:04X} to ${first + len(data) - 1:04X}, {len(data):,} bytes, starts at ${start:04X}')


# (what is in Microchess's source, how often, what goes there instead). It was last for a 65C02 with a serial chip. An Apple 1
# has its keyboard and its screen, and the monitor prints bytes in hex
CHESS = [
    ('   CPU 65C02\n', 1, ''), ('   PAGE 0,132\n', 1, ''), ('                JSR     INIT_6551\n', 1, ''),
    # the ROM sends a line feed after every CR by itself
    ("""        \tLDA   \t#$0A
\t\tJSR   \tSYSCHOUT\t; PRINT ONE ASCII CHR - LF
""", 1, ''),
]
CONSOLE = """
SYSKIN  LDA $D011
        BPL SYSKIN
        LDA $D010
        AND #$7F
        RTS
SYSCHOUT JSR $FFEF              ; the monitor's ECHO. What calls this counts on Z being off afterwards
        ORA #0
        RTS
SYSHEXOUT JMP $FFDC             ; the monitor's PRBYTE
"""


def chess():
    """(the address of the first byte, the bytes, the assembler) of Microchess"""
    out = []
    for line in open(os.path.join(A1, 'chess', 'Microchess6502.txt'), encoding='latin-1', newline='').read().replace('\r\n', '\n').split('\n'):
        # its names are in small letters here and in capitals there, and mean the same. What is in quotes stays
        parts = re.split(r'("[^"]*"|;.*)', line)
        out.append(''.join(x if x[:1] in ('"', ';') else x.upper().replace('*=', 'ORG ').replace('ASC', 'DB') for x in parts))
    text = re.sub(r'(?m)^END\b|\bEND(?=            )', 'OPENED', '\n'.join(out))        # (END is the assembler's own word)
    for there, times, new in CHESS:
        assert text.count(there) == times, there
        text = text.replace(there, new)
    first, last = text.index('; 6551 I/O Support Routines'), text.index('BANNER\t')
    text = text[:first] + CONSOLE + text[last:]
    a = assemble(re.sub(r'#"(.)"', r"#'\1'", text))
    return a.image() + (a,)


def chess_file():
    first, data, a = chess()
    save('CHESS.A1', bytes((first & 255, first >> 8) * 2) + data)
    print(f'Microchess: ${first:04X} to ${first + len(data) - 1:04X}, {len(data):,} bytes')


HEAPLIM = 0xC0                  # B8Script's heap ends below this page, and its skip cache has it: the card's code is in the next


def b8s(clone, checked=1):
    """The same for B8Script: our front, and the base build behind it."""
    front = open(os.path.join(A1, 'b8front.asm'), encoding='utf-8').read()
    text = open(os.path.join(clone, 'B8Script-interpreters', '6502', 'b8s-6502.asm'), encoding='utf-8').read()
    start = 0
    for _ in range(2):                                  # the front's length says where the interpreter goes
        first = assemble(front, HEAPLIM=HEAPLIM, START=start)
        start = first.image()[0] + len(first.image()[1])
    n = first.names
    a = assemble(text, CHECKED=checked, ANSI=1, SPEED=1, KEY=n['KEY'], CONOUT=n['CONOUT'], EXIT=n['EXIT'], HEAPLIM=HEAPLIM, FTAB=start)
    assert a.names['PROG'] == n['PROG']
    return first.image()[0], first.image()[1] + a.image()[1], a


def b8s_file(clone):
    first, data, a = b8s(clone)
    save('B8SCRIPT.A1', bytes((first & 255, first >> 8) * 2) + data)
    print(f'B8Script: ${first:04X} to ${first + len(data) - 1:04X}, {len(data):,} bytes, of which the interpreter is {len(a.image()[1]):,}')


def save(name, data):
    os.makedirs(FILES, exist_ok=True)
    open(os.path.join(FILES, name), 'wb').write(data)


def games():
    """Five C programs by Jeff Tranter, compiled with games/c/apple1.s in front, Jeff Jetton's Worple as it came, and Fred Stark's Mandelbrot."""
    c = os.path.join(A1, 'games', 'c')
    with tempfile.TemporaryDirectory() as made:
        for name in ('farm', 'castle', 'prisoner', 'bunker', 'yum'):
            for file in (name + '.c', 'apple1.s', 'apple1.cfg'): shutil.copy(os.path.join(c, file), made)   # (cc65 leaves its pieces beside the source)
            subprocess.run(['cl65', '-t', 'none', '-Oirs', '-C', 'apple1.cfg', '-o', name + '.bin', name + '.c', 'apple1.s'], cwd=made, check=True)
            save(name.upper() + '.A1', bytes((0, 3) * 2) + open(os.path.join(made, name + '.bin'), 'rb').read())
    save('WORPLE.A1', bytes((0, 3) * 2) + open(os.path.join(A1, 'games', 'worple', 'worple.bin'), 'rb').read()[2:])    # (its first two bytes say where it goes)
    with tempfile.TemporaryDirectory() as made:
        out = os.path.join(made, 'mandelbrot65.bin')
        subprocess.run(['xa', '-C', '-XCA65', '-o', out, os.path.join(A1, 'games', 'mandelbrot65', 'mandelbrot65.asm')], check=True)
        save('MANDEL65.A1', bytes((0x80, 2) * 2) + open(out, 'rb').read())


def rom():
    for name in ('monitor', 'card'):
        first, data = assemble(open(os.path.join(A1, name + '.asm'), encoding='utf-8').read()).image()
        open(os.path.join(A1, name + '.bin'), 'wb').write(data)
        print(f'{name}: ${first:04X} to ${first + len(data) - 1:04X}, {len(data):,} bytes')


def main(args):
    clone = os.path.join(ROOT, '..', 'B8Script')
    if '--clone' in args:
        at = args.index('--clone')
        clone = args[at + 1]
        del args[at:at + 2]
    if args[:1] == ['rom']: rom()
    elif args[:1] == ['basic']: basic_file()
    elif args[:1] == ['b8s']: b8s_file(clone)
    elif args[:1] == ['chess']: chess_file()
    elif args[:1] == ['games']: games()
    elif len(args) == 2 and args[0] == 'card':
        c = cardfile.Card()
        c.format()
        for name in sorted(os.listdir(FILES)): c.write(name.encode(), open(os.path.join(FILES, name), 'rb').read())
        cardfile.save(args[1], c)
        print(f'{args[1]}: ' + ', '.join(name.decode() for _, name, _ in c.files()))
    else:
        print(__doc__)
        return 2


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
