#!/usr/bin/env python3
"""The programs picked from the FLEX archive, on disks of their own: docs/6809-programs.md has the list.

    python3 tools/flexpicks.py ARCHIVE OUT

ARCHIVE is a folder of the archive's .DSK files (https://www.swcprivacy.com/flex, its "all disks" zip). OUT gets one
.DSK for each disk below. Nothing from the archive is kept in this repository: this script is how its disks are made.

  GAMES     the games in 6809 code: the adventures, chess, Life, ESTHER
  BASIC     the BASIC games that run in TSC's BASIC (and two that need XBASIC)
  TOOLS     DynaCalc set up for ANSI, the Forths, PL/9, Small C, the disassemblers, SWEEP, PIE, RAMEDIT, AUTOTASK
  SERIAL    the programs for a second serial port: Kermit, MODEM, CMODEM, TNC, UPLOAD, UNITERM, DIAL, TERMFLEX, REMOTE
  FREE      the three whose notices let them be passed on: Small C, SWEEP and Rowland's Kermit, from banks/computers/flex/software/free/
            (tools/build_flex.py's free_disk(), which is the page's drive 2)
  MCCOSHC, INTROLC, JMCC, KERMITC, PIESRC    archive disks as they are: three C compilers, Kermit in C, PIE's source

A file keeps its name, its date and its kind (a random file stays one). Names in small letters stay so: ADVENT.CMD
asks for advent1.dat. A name that two programs share is renamed on the way, where the table says NAME>NEWNAME.

DynaCalc is installed here as its own INSTALL.CMD would do it, on the 6809 bench (tools/test_6809.py builds it):
DYNACALC.CMD is written from DYNACALC.COR with the answers in INSTALL_KEYS. Its other files are put on TOOLS too,
so INSTALL can be run again for another terminal."""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import build_flex                                       # noqa: E402
import flexdisk                                         # noqa: E402

# ---- the BASIC games that ran, and the archive disk each came from (docs/6809-programs.md, Fun, row 5). DIET, POET,
#      BIORYTM, SNOOPY, ADVENTUR, BINGO and MONSTER stop with another BASIC's errors, so they are not here
BASIC_GAMES = {
    'BASIC_1': 'LIFETIME CIVILWAR HEXPAWN SPACEWAR SWARINST FOOTBALL FROGRACE HANGMATH BLUFF BUCCE CHASE EASTER HATE '
               'KING KLINGONC MANDALA QUBIC ROCKET2 STARTRAD SUMER TEASER WARI WORDSRCH YAHTZEE YATZINST AMAZIN BATTLE '
               'BULLCOW CAN-AM DOGS FLTPLAN GTCIRCL HEDGE INSANITY METRIC MYSTERY NET NICOMA NUMBER ROADRACE ROULETTE '
               'SALVO SNARK SWITCH TOWER',
    'BASIC_3': 'BACKGAM HAMURABI',
    'BASIC_8': 'BANNER BLACKJAK SORCERY AWARI LUNARLAN',
    'AB004': 'WUMPUS', 'AB008': 'LIFE', 'AB011': 'QUEST',
    'AB009': 'LETTER GOLF DICE MASTER CRAPS',
    'AB010': 'CALENDER HANGMAN LUNAR',
    'AB014': 'ELIZA OTHELLO TREK',
    'AB015': 'EVILK REVERSI GOTOHELL GOBANG MOONL',
    'FLEX2001': 'BOWLING DAYTONA TWONKY BASEBALL BOMBARD CHECKERS',
    'DISK102': 'WORLDWAR WORD',                         # WORD runs in XBASIC
    'LIB39': 'MANDBROT',                                # XBASIC
    'DRU_14': 'CALENDAR',
}

# ---- each new disk: [(archive disk, 'the files it gives')]. NAME>NEW renames one
DISKS = {
    'GAMES': [
        ('ADVENT1', 'ADVENT.CMD advent1.dat advent2.dat advent3.dat advent4.dat advent5.dat advent6.dat wordlist.txt'),
        ('ADVGAMES', 'ADV9.CMD ALRUN1.CMD PIRATES.AL1 ADVLAND.AL1 ALRUN2.CMD CRYSTAL.AL2 SANCTUM9.CMD CHESS.CMD>CHESS2.CMD'),
        ('AB135', 'CHESS.CMD RAPIER.CMD'),
        ('PATCH', 'CALIXTO.CMD SANCTUM.CMD'),
        ('DISK16', 'LIFE.CMD LIFE.C STONES.C HANGMAN.C'),
        ('ESTHER', 'ESTHER9.CMD ESTHER9.TXT ESTHER.HLP'),
    ],
    'BASIC': [(disk, ' '.join(name + '.BAS' for name in names.split())) for disk, names in BASIC_GAMES.items()],
    'TOOLS': [
        ('DYNACALC', 'DYNACALC.COR DYNAC-1.BIN DYNAC-2.BIN INSTALL.CMD KEYASIGN.TXT ANSI.TRM CT-82.TRM CT-82-92.TRM '
                     'C8200.TRM C8200-92.TRM C82-W.TRM C82-W-92.TRM H-1400.TRM H-1420.TRM H-1500.TRM ADDS-VPT.TRM H-19.TRM '
                     'ACT-IV.TRM ADM-3A.TRM FOCUS.TRM TV-912.TRM ADDS-3A.TRM PE-550.TRM INFO-100.TRM IQ-120.TRM '
                     'DEMO-IND.CAL DEMO-CIR.CAL DEMO-PLT.CAL DEMO-NPV.CAL DEMO-FWD.CAL DEMO-COL.CAL DEMO-ROW.CAL'),
        ('X4TH09M', 'XFORTH.COR XFORTH.CMD FORTH.CMD ERRORS.SYS>XFERRORS.SYS DMATH.FTH ASMB.FTH ALL20X80.FTH CT82.FTH '
                    'ED64.FTH ACTV.FTH CODESHET.TXT LOAD16.FTH LOAD32.FTH SAMPLES.FTH COMPILER.FTH NUMOUT.FTH MATH.FTH '
                    'EDCOMMON.FTH TTYED.FTH BLOCKED.FTH REPORTER.FTH FILER.FTH STRINGS.FTH TOOLKIT.FTH FILES.FTH '
                    'ERRORS.FTH JOURNAL.FTH JOURNAL.DAT MAKECMD.FTH HEATH19.FTH GIMIXVD.FTH TEST.FTH'),
        ('EFORTH', 'EFORTH.CMD EFORTH.COR'),
        ('BB055', 'PL9.CMD PL9_TD.CMD SETPL9.CMD PL9.ERR GROCERY.PL9 GROCRIES.DAT GROCERY.CMD TERMSUBS.LIB HEXIO.LIB '
                  'BITIO.LIB HARDIO.LIB STRSUBS.LIB BASTRING.LIB FLEX.LIB SCIPACK.LIB REALCON.LIB REALIO.LIB NUMCON.LIB '
                  'SORT.LIB IOSUBS.LIB TRUFALSE.DEF HEXGLOBL.DEF GETCHNE.TXT GETCHNE.OUT GETCHNE.GEN GENPL9.BAS '
                  'GENPL9.BAC SWI_PL9.PL9 SWI_PL9.CMD'),
        ('SMALLC_2', 'SMALLC.CMD READ-ME.TXT READ-ME2.TXT NOTES.TXT RUN9.C IO9.C RUN9.ASM RUN1.ASM TRACE.ASM TRACE.TXT '
                     'TRACE.CMD HELLO.C PRIME.C PRIME.ASM'),
        ('DISK08', 'SLEUTH.CMD PIE.CMD'),
        ('AB089', 'DYNAMITE.CMD DISLBL09.BIN DISLBL00.BIN MFLEXLBL.BIN SBUGLBL.BIN SWTBGLBL.BIN'),
        ('LIB29', 'SWEEP.CMD SW.CMD SWEEP.TXT'),
        ('AB071', 'RAMEDIT.CMD RAMEDIT.TXT'),
        ('AUTOTSK', 'AUTOTASK.CMD AUTOTASK.SML AUTOTASK.TXT AUTOGEN.BAS BDUMP.CMD BDUMP.TXT MCOMMAND.CMD MCOMMAND.TXT '
                    'DROP.CMD DROP.TXT CATALOG.CMD CATALOG.TXT HELLO.MNU PRINTER.MNU DEVELOP.MNU MENUMAN.MNU '
                    'TERMINAL.MNU XAMP3.TXT XAMP13.TXT XAMP14.TXT XAMP15.TXT XAMP15A.TXT SYMBOLS.TXT CONTROL.TXT '
                    'REQUESTS.TXT DOCCHKAU.TXT SURCH.TXT MENU.TXT LEARNS.TXT LONG.TXT DOCCHK.TXT'),
    ],
    'SERIAL': [
        ('LIB29', 'KERMIT.CMD KERMIT.TXT'),
        ('BB138', 'KERMIT.CMD>EICKERM.CMD KERMIT.TXT>EICKERM.TXT'),
        ('DISK08', 'MODEM.CMD'),
        ('6809BOOT', 'MODEM69.CMD MODEM9.CMD'),
        ('CFILES2', 'modem.h modem1.c modem2.c modem3.c docmnd.mlb stat.mlb status.mlb'),
        ('DISK12', 'CMODEM.CMD CMODEM.C CMODINIT.C CMODIOBF.C CMODMAIN.C CMODOPTS.C CMODSYS.C CMODTERM.C CMODXFER.C '
                   'CMODINIT.ASM CMODIOBF.ASM CMODMAIN.ASM CMODOPTS.ASM CMODSYS.ASM CMODTERM.ASM CMODXFER.ASM '
                   'CMODASM.INC RS232F.ASM DISPLAY.ASM CHEAD.A STDIO.A STDIO.H CTYPE.H FLEX.H EXTIO.C BUILD.TXT '
                   'MAKEFILE.TXT'),
        ('BB114', 'TNC.CMD'),
        ('BB069', 'UPLOAD.CMD UPLOAD.TXT UNITERM.CMD UNITERM.TXT'),
        ('INTROL_CSOURCE', 'UPLOAD.C'),
        ('V9_PROD', 'UPLOAD.ASM'),
        ('FLEX4SYS', 'DIAL.CMD SEND2.CMD'),
        ('WORK14', 'DIAL.TXT SEND2.TXT RECEV2.TXT RECEV2.BIN'),
        ('PL9TOOLS', 'TERMFLEX.CMD TERMFLEX.PL9 T6850I30.ASM T6850I96.ASM T6850P30.ASM TPH-300.ASM TPH-9600.ASM'),
        ('REMOTE', 'REMOTE.CMD REMOTE.TXT REMCMD.TXT REMDSK.TXT REMODEM.TXT REMIO.TXT REMCRT.TXT REMDPAGE.TXT '
                   'REMMSG.TXT FORBID.TXT BRTABLE.TXT LABEL.TXT>REMLABEL.TXT'),
    ],
}
# ---- archive disks put in OUT as they are (a short track 0 made as long as the others)
WHOLE = {'MCCOSHC': 'SJT022', 'INTROLC': 'BB174', 'JMCC': 'C001', 'KERMITC': 'BB178', 'PIESRC': 'PIE_SJT033'}

# ---- DynaCalc's INSTALL, as docs/6809-programs.md has it: no S-BUG; input by a routine of our own, FLEX's INCHNE at
#      $D370; proceed; the key 1 as a test; an ANSI terminal named VMH11 ANSI; the arrow keys and bell as given;
#      no setup or reset strings; inverse video for HILITE (ESC [7m, and ESC [0m); the backspaces and the printer
#      as given; keep the helps; change nothing
INSTALL_KEYS = 'ASN W=1\r1.INSTALL\rN3D370\rY1YYVMH11 ANSI\r    \r\r..$1B[7m.$1B[0m...   \r\r..\rY\r'


def archive_disk(folder, name):
    disk = flexdisk.Disk(open(os.path.join(folder, name + '.DSK'), 'rb').read())
    return flexdisk.Disk(flexdisk.plain(disk))


def entries(spec):
    """'A.CMD B.TXT>C.TXT' -> [('A.CMD', 'A.CMD'), ('B.TXT', 'C.TXT')]"""
    return [tuple(word.split('>')) if '>' in word else (word, word) for word in spec.split()]


def dynacalc(folder):
    """DYNACALC.CMD as INSTALL writes it, for ANSI: the archive's DYNACALC disk on drive 1, FLEX on drive 0."""
    import test_6809 as t
    t.setup()
    path = os.path.join(t.B, 'dynacalc.img')
    t.card(path, t.system_disk(), archive_disk(folder, 'DYNACALC'))
    rc, text, err = t.bench('flex', t.ROM, os.path.join(t.B, 'rom.cfg'), keys=t.DATE + INSTALL_KEYS.encode(),
                            env=dict(MODEL_CARD=path, MODEL_CARD_OUT=path + '.out', M6809_MAX='4000000000'))
    if 'INSTALLATION COMPLETE!' not in text:
        sys.exit('DynaCalc\'s INSTALL did not finish:\n' + text.replace('\r', '')[-2000:])
    for drive in (0, 1):
        try:
            return t.drive(path + '.out', drive).read('DYNACALC.CMD')
        except KeyError:
            pass
    sys.exit('DynaCalc\'s INSTALL said it finished, and wrote no DYNACALC.CMD')


def make(folder, name, picks, extra=()):
    """A new disk of the files picked, big enough for them, with room to spare."""
    got = []                                            # (name on the new disk, bytes, random, date)
    for source, spec in picks:
        disk = archive_disk(folder, source)
        for old, new in entries(spec):
            f = disk.find(old)
            got.append((new if old != new else f['name'], disk.read(old), f['random'], f['date']))
    got += extra
    seen = {}
    for new, *_ in got:
        if new.upper() in seen:
            sys.exit(f'{name}: two files are called {new}')
        seen[new.upper()] = True
    sectors = sum(-(-len(data) // flexdisk.DATA) + (2 if random else 0) for _, data, random, _ in got)
    tracks = max(80, -(-sectors * 3 // 2 // 72) + 1)    # half as much again free
    out = flexdisk.new(tracks, 72, name, date=(12, 29, 26))
    for new, data, random, date in got:
        out.write(new, data, random=random, date=date if any(date) else None, as_given=new != new.upper())
    return out


def main(argv):
    if len(argv) != 2:
        sys.exit(__doc__)
    folder, out = argv
    os.makedirs(out, exist_ok=True)
    installed = [('DYNACALC.CMD', dynacalc(folder), 0, (12, 29, 26))]
    for name, picks in DISKS.items():
        disk = make(folder, name, picks, installed if name == 'TOOLS' else ())
        open(os.path.join(out, name + '.DSK'), 'wb').write(bytes(disk.d))
        print(f'{name + ".DSK":12} {len(disk.files()):4} files {len(disk.d) // 1024:6} KB')
    disk = build_flex.free_disk(date=(12, 29, 26))
    open(os.path.join(out, 'FREE.DSK'), 'wb').write(bytes(disk.d))
    print(f'{"FREE.DSK":12} {len(disk.files()):4} files {len(disk.d) // 1024:6} KB   (banks/computers/flex/software/free/)')
    for name, source in WHOLE.items():
        disk = archive_disk(folder, source)
        open(os.path.join(out, name + '.DSK'), 'wb').write(bytes(disk.d))
        print(f'{name + ".DSK":12} {len(disk.files()):4} files {len(disk.d) // 1024:6} KB   ({source} as it is)')


if __name__ == '__main__':
    main(sys.argv[1:])
