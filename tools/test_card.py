#!/usr/bin/env python3
"""Files on an SD card: both ROMs on the fast model (tools/model.c), whose card is a strict one.

    python3 tools/test_card.py [--clone PATH] [driver] [b8s] [basic] [both] [keys] [pdp8]

  driver  the card's routines, through both ROMs' commands: every error, a card that is slow
          to answer, a card pulled out at every kind of moment. None may hang
  b8s     B8Script: save and load an empty program, one line, the biggest that fits, and all
          of B8Script's games and programs. What comes back is the same byte for byte
  basic   the same for BASIC, with the programs in banks/languages/basic/programs
  both    a card from one ROM read by the other and by tools/card.py, a full directory, a
          name that is there already, and a card that is not ours: neither ROM may write a
          byte to it, whatever is typed. Then FORMAT.BAS or tools/EMPTY.IMG.xz makes it ours
  keys    keys typed while the card works, at the full speed of the serial line
  pdp8    the PDP-8's two drives, by tools/card.py alone

With none named, it does them all. A ROM that has not been built is left out. b8s needs a clone
of https://github.com/robbbates/B8Script, by default beside this repository. In every run the model's card must find nothing wrong with
how it is driven, unless the card was pulled out.
"""
import glob
import gzip
import json
import os
import random
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import card as cardfile                                 # noqa: E402
import harness_vmh11                                      # noqa: E402
import places                                             # noqa: E402

ROOT = harness_vmh11.ROOT
TMP = tempfile.mkdtemp()
fails = 0


def have(rows):
    """Those rows of a table whose ROM, which comes first, has been built."""
    rows = [row for row in rows if os.path.exists(places.rom(row[0] + '.json'))]
    print('  (for ' + ' and '.join(row[0] for row in rows) + ')')
    return rows


def fail(what):
    global fails
    fails += 1
    print('  FAIL ' + what)


class Run:
    """One session at a ROM, key for key, with a card. image is the card, or its first bytes (None: an
    empty card), and afterwards .image is what the card holds, .out what was printed and .wrong what
    the card found wrong."""

    def __init__(self, rom, keys, image=None, opts='', maxsteps=40_000_000_000):
        harness_vmh11.build()
        s = json.load(open(places.rom(rom + '.json')))['symbols']
        before, after = os.path.join(TMP, 'in.img'), os.path.join(TMP, 'out.img')
        (image if isinstance(image, cardfile.Card) else cardfile.Card(image or b'')).save(before)
        env = dict(os.environ, MODEL_CARD=before, MODEL_CARD_OUT=after, MODEL_CARD_OPTS=opts, MODEL_CARD_COUNT='1', **harness_vmh11.watched(rom))
        job = b'0 %d 0\n0 %d\n' % (maxsteps, len(keys)) + keys
        path = places.rom(rom + '.bin')
        if rom == 'basic':
            args = [str(s['KEY']), '65535', '65535', '0', '0', 'lsr', str(s['EMIT0'])]
        else:
            args = [str(s['KEY']), '65535', str(s['PROG']), '0', str(s['START'])]
        p = subprocess.run([harness_vmh11.MODEL, 'run', path] + args, input=job, capture_output=True, env=env)
        if p.returncode or harness_vmh11.faults(p.stderr):
            raise RuntimeError(p.stderr[-300:])
        head, rest = p.stdout.split(b'\n', 1)
        self.ended, self.out = head.split()[0].decode(), rest[:int(head.split()[2])]
        err = p.stderr.decode().split('\n')
        self.steps = int([line for line in err if line.isdigit()][0])
        self.wrong = [line for line in err if line.startswith('card:')]
        count = [line for line in err if line.startswith('card=')][0].split()
        self.reads, self.writes, self.clocks, self.fastest = int(count[1]), int(count[3]), int(count[5]), int(count[7])
        self.image = cardfile.Card.load(after)


def ok(run, what, pulled=False):
    """A run must end waiting for a key, and the card must have found nothing wrong."""
    if run.ended != 'needkey':
        fail(f'{what}: it did not come back ({run.ended})')
    elif run.wrong and not pulled:
        fail(f'{what}: {run.wrong[0]}')
    else:
        return True


def stored(text):
    return text.replace(b'\r\n', b'\n').replace(b'\r', b'\n').replace(b'\n', b'\r\n')


def blank():
    c = cardfile.Card()
    c.format()
    return c


# ---- the keys of each ROM
def b8_save(text, name):
    return b'\x12' + text + b'\x1a' + name + b'\x13'


def b8_load(name):
    """The keys, and what must be printed if the text is `text`."""
    return name + b'\x0f\x17', lambda text: b'>' + name + b'\r\n>\r\n' + text + b'>'


def basic_listing(out):
    """What LIST printed, from a session that ends with LIST."""
    return out[out.rindex(b'LIST\r\n') + 6:out.rindex(b'OK\r\n')]


def row(*names):
    """What a ROM shows of these files: five on a line, 16 characters for each. The fifth has no spaces after it"""
    lines = [names[i:i + 5] for i in range(0, len(names), 5)]
    return b''.join(b''.join(n.ljust(16) if i < 4 else n for i, n in enumerate(line)) + b'\r\n' for line in lines)


def driver():
    print('driver:')
    tiny = b8_save(b'1 2+#\r\n', b'A')
    for rom, keys, messages in have((('b8script', b'\x04', {'none': b'No card', 'old': b'Old card', 'fail': b'Card failed'}),
                                ('basic', b'FILES\r', {'none': b'?NC ERROR', 'old': b'?OC ERROR', 'fail': b'?IO ERROR'}))):
        for opts, want in (('out=1', 'none'), ('kind=1', 'old'), ('kind=2', 'old'), ('kind=3', 'fail')):
            run = Run(rom, keys, blank(), opts)
            if want == 'old':       # Both ROMs look for their page on the card at the start, and turn it away in the middle of an answer. The second
                                    # command begins by letting go of it, as it always did, and then the model says that the answer was not fetched
                run.wrong = [line for line in run.wrong if 'before its answer had been fetched' not in line]
            if ok(run, f'{rom}, {opts}') and messages[want] not in run.out:
                fail(f'{rom}, {opts}: it said {run.out[-30:]!r}')
        run = Run(rom, keys, blank(), 'out=1,floats=1')         # no card, and a data line that reads low
        if ok(run, f'{rom}, no card and a low line') and messages['none'] not in run.out:
            fail(f'{rom}, no card and a low line: it said {run.out[-30:]!r}')
    run = Run('b8script', tiny, blank(), 'wfail=1')
    if ok(run, 'a card that will not write') and b'Card failed' not in run.out:
        fail(f'a card that will not write: it said {run.out[-30:]!r}')
    if os.path.exists(places.rom('basic.json')):
        run = Run('basic', b'10 REM\rSAVE "A"\r', blank(), 'wfail=1')
        if ok(run, 'BASIC, a card that will not write') and b'?IO ERROR' not in run.out:
            fail(f'BASIC, a card that will not write: it said {run.out[-30:]!r}')
    # the clock
    run = Run('b8script', tiny + b'\x04', blank())
    ok(run, 'save and list')
    print(f'  the clock: {run.fastest} steps at the fastest, which is {7372.8 / run.fastest:.0f} kHz')
    if run.fastest < 19:
        fail('the clock is faster than 400 kHz')
    # a card that is slow in every way it may be
    text = b''.join(b'%d "line"$\r\n' % i for i in range(120))
    keys, want = b8_load(b'A.B8S')
    for opts in ['ncr=%d' % n for n in range(9)] + ['tok=2000', 'busy=5000', 'tries=200', 'ncr=8,tok=1500,busy=6000,tries=150']:
        run = Run('b8script', b8_save(text, b'A'), blank(), opts)
        saved = run.image
        if not ok(run, f'a slow card, {opts}: save'):
            continue
        run = Run('b8script', keys, saved, opts)
        if ok(run, f'a slow card, {opts}: load') and run.out != want(text):
            fail(f'a slow card, {opts}: what was loaded is not what was saved')
    run = Run('b8script', b'\x04', blank(), 'tries=300')                # it never starts: 255 tries, and then it is said
    if ok(run, 'a card that never starts') and b'Card failed' not in run.out:
        fail('a card that never starts: it was not said')
    for opts in ('tok=30000', 'busy=30000'):                            # slower than the wait is long
        run = Run('b8script', b8_save(text, b'A') + b'\x04', blank(), opts)
        if ok(run, f'a card that is too slow, {opts}', pulled=True) and b'Card failed' not in run.out:
            fail(f'a card that is too slow, {opts}: it was not said')
    # pulled out while it starts, and during a save and a load. (Not during a list: nobody does that, and it is not worth a byte of ROM)
    rng = random.Random(1)
    for rom, keys, again, listed in have((('b8script', b8_save(text, b'A') + b'A\x0f', b'\x04', b'B.B8S'),
                                     ('basic', b'10 REM ' + b'X' * 200 + b'\r20 PRINT 1\rSAVE "A"\rLOAD "A"\r', b'FILES\r', b'B.BAS'))):
        c = cardfile.Card()
        c.format()
        c.write(b'B.B8S', b'1 2+#\r\n')
        c.write(b'B.BAS', b'10 REM\r\n')
        for start in (None, c):                                 # a card that is not ours, and one that is
            whole = Run(rom, keys, start)
            ok(whole, f'{rom}: the session with the card left in')
            if start is None and (whole.writes or whole.image.end()):
                fail(f'{rom}: a card that is not ours was written to')
            moments = sorted(set(rng.randrange(1, whole.clocks) for _ in range(40)))
            hung = 0
            for at in moments:
                # It is put back in the same moment, as a new card is. The machine must be back at its
                # prompt within 8 seconds of its own time more than the session takes with the card left in
                run = Run(rom, keys + again, start, f'pull={at},back=20', maxsteps=whole.steps + 60_000_000)
                if start is None and (run.writes or run.image.end()):
                    fail(f'{rom}: a card that is not ours was written to, pulled out after {at} clocks')
                if run.ended != 'needkey':
                    hung += 1
                    fail(f'{rom}: pulled out after {at} clocks, it did not come back ({run.ended})')
                    if hung > 3:
                        break
            for at in moments[::10]:                                    # and when it is in again, the next command works
                run = Run(rom, keys, start, f'pull={at}', maxsteps=whole.steps + 60_000_000)
                if run.ended != 'needkey':
                    fail(f'{rom}: pulled out after {at} clocks and left out, it did not come back ({run.ended})')
                image = run.image if run.image.ours() and run.image.ours('BAS') else c
                run = Run(rom, again, image)
                if ok(run, f'{rom}: after a card was pulled out at {at}') and listed not in run.out and image == c:
                    fail(f'{rom}: after a card was pulled out at {at}, the next listing was {run.out[-40:]!r}')
            print(f'  {rom}, a card {"that is not ours" if start is None else "that is ours"}: pulled out at {len(moments)} moments of {whole.clocks:,} clocks')


def b8s(clone):
    print('B8Script:')
    big = (b'"0123456789"$ ' * 5000)[:61695 - 2] + b'\r\n'               # its NUL is the last byte below $F900
    cases = [('an empty program', b''), ('one line', b'1 2+#\r\n'), ('one line with no end', b'"x"$'),
             ('511 bytes', b'x' * 509 + b'\r\n'), ('512 bytes', b'x' * 510 + b'\r\n'), ('513 bytes', b'x' * 511 + b'\r\n'),
             ('the biggest that fits, 61,695 bytes', big)]
    for path in sorted(glob.glob(os.path.join(clone, 'games', '*.B8S')) + glob.glob(os.path.join(clone, 'programs', '*.B8S'))):
        cases.append((os.path.basename(path), stored(open(path, 'rb').read())))
    image, names = blank(), []
    for n, (what, text) in enumerate(cases):
        name = b'F%d' % n
        run = Run('b8script', b8_save(text, name), image)
        if not ok(run, f'{what}: save'):
            continue
        image = run.image
        names.append(name + b'.B8S')
        if image.read(name + b'.B8S') != text:
            fail(f'{what}: tools/card.py does not read back what was saved')
        keys, want = b8_load(name)
        run = Run('b8script', keys, image)
        if ok(run, f'{what}: load') and run.out != want(text):
            fail(f'{what}: what was loaded is not what was saved')
    run = Run('b8script', b'\x04', image)
    if ok(run, 'the listing') and run.out != b'>\r\n' + row(*names) + b'>':
        fail('the listing does not have every file')
    run = Run('b8script', b8_save(big + b' ', b'TOOBIG'), image)       # one byte more: it says so, and the card is as it was
    if ok(run, 'too big') and (not run.out.endswith(b'Too big\r\n>') or run.image != image):
        fail(f'a program of 61,696 bytes: {run.out[-30:]!r}')
    # a program after a load runs, and its words are the new program's
    run = Run('b8script', b' [A 7#]\r' + b'F1\x0f' + b'\x07', image)
    if ok(run, 'run after a load') and not run.out.endswith(b'>\r\n3\x1b[?25h\r\n>'):
        fail(f'a loaded program did not run: {run.out[-40:]!r}')
    print(f'  {len(cases)} programs saved and loaded: the same byte for byte, and tools/card.py reads the same')


def basic():
    print('BASIC:')
    cases = [('an empty program', []), ('one line', [b'10 PRINT "HI"'])]
    cases.append(('the biggest that fits', [b'%d REM %s' % (n, bytes([65 + n % 26]) * 240) for n in range(1, 90)]))
    for path in sorted(glob.glob(os.path.join(places.programs('basic'), '*.BAS'))):
        cases.append((os.path.basename(path), [line for line in open(path, 'rb').read().replace(b'\r', b'').split(b'\n') if line]))
    image = blank()
    for n, (what, lines) in enumerate(cases):
        typed = b''.join(line + b'\r' for line in lines)
        name = b'P%d' % n
        run = Run('basic', typed + b'SAVE "' + name + b'"\r' + b'LIST\r', image)
        if not ok(run, f'{what}: save'):
            continue
        image, listing = run.image, basic_listing(run.out)
        if what == 'the biggest that fits' and (b'?OM ERROR' not in run.out or len(listing) < 19000):
            fail('the biggest that fits: it was not the biggest')
        if image.read(name + b'.BAS') != listing:
            fail(f'{what}: the file is not the listing')
        run = Run('basic', b'1 REM GOES\rLOAD "' + name + b'"\rLIST\r', image)
        if ok(run, f'{what}: load') and basic_listing(run.out) != listing:
            fail(f'{what}: what was loaded is not what was saved')
        if what == 'SIEVE.BAS':                                        # and it runs
            run = Run('basic', b'LOAD "' + name + b'"\rRUN\r', image)
            want = Run('basic', typed + b'RUN\r', image)
            if run.out.split(b'RUN\r\n')[-1] != want.out.split(b'RUN\r\n')[-1]:
                fail('SIEVE.BAS does not run the same after a load')
    print(f'  {len(cases)} programs saved and loaded: each listing the same byte for byte, and tools/card.py reads the same')
    # a statement after SAVE on its line, a name that is no string, a line with no number in a file
    run = Run('basic', b'10 PRINT 1\rSAVE "A":PRINT 7\rSAVE 5\r', image)
    if ok(run, 'SAVE and then a statement') and (b'\r\n 7 \r\nOK' not in run.out or b'?TM ERROR' not in run.out):
        fail(f'SAVE and then a statement: {run.out[-60:]!r}')
    c = image.copy()
    c.write(b'MIX.BAS', b'10 PRINT 1\r\nPRINT 5\r\n20 PRINT 2\r\n')
    run = Run('basic', b'LOAD "MIX"\rLIST\r', c)
    if ok(run, 'a line with no number') and basic_listing(run.out) != b'10 PRINT 1\r\n':
        fail(f'a line with no number in a file should end the load: {run.out[-80:]!r}')
    # FORMAT.BAS formats a card by itself, whatever was on it, and only when told to
    text = open(os.path.join(places.programs('basic'), 'FORMAT.BAS'), 'rb').read()
    junk = bytes((n * 37 + 11) & 255 for n in range(512)) * 40
    run = Run('basic', text + b'RUN\rY\r', junk)
    want = cardfile.Card(junk)
    for f in cardfile.FOLDERS.values():
        want.put(f << 16, b'B1' + bytes(16 * 512 - 2))
    if ok(run, 'FORMAT.BAS') and run.image != want:
        fail('FORMAT.BAS did not leave the mark and 16 sectors of 0 in each folder, and the rest as it was')
    print(f'  FORMAT.BAS takes {run.steps * 135.6e-9:.0f} seconds')
    run = Run('basic', text + b'RUN\rN\r', junk)
    if ok(run, 'FORMAT.BAS, told no') and run.image != cardfile.Card(junk):
        fail('FORMAT.BAS wrote to the card when told not to')
    for folder in 'P', 'ST', 'C', 'PET', 'ELF':
        run = Run('basic', text + b'RUN\r' + folder.encode() + b'\r', junk)
        want = cardfile.Card(junk)
        want.put(cardfile.FOLDERS[folder] << 16, b'B1' + bytes(16 * 512 - 2))
        if ok(run, f'FORMAT.BAS, for {folder} alone') and run.image != want:
            fail(f'FORMAT.BAS, told {folder}, did something else than that folder')
        print(f'  and for the folder {folder} alone {run.steps * 135.6e-9:.0f} seconds')


def both(clone):
    print('both:')
    text = stored(open(os.path.join(clone, 'programs', 'SIEVE.B8S'), 'rb').read()) if clone else b'1 2+#\r\n'
    lines = b'10 FOR I=1 TO 3\r20 PRINT I*I\r30 NEXT\r'
    run = Run('b8script', b8_save(text, b'SIEVE'), blank())             # B8Script saves on a formatted card,
    ok(run, 'B8Script on a formatted card')
    run = Run('basic', lines + b'SAVE "SQ"\rLIST\rFILES\r', run.image)  # BASIC adds a file, and lists only its own,
    ok(run, 'BASIC on B8Script\'s card')
    listing = run.out[run.out.index(b'LIST\r\n') + 6:run.out.index(b'OK\r\nFILES')]
    if not run.out.endswith(b'FILES\r\n' + row(b'SQ.BAS') + b'OK\r\n'):
        fail(f'BASIC lists B8Script\'s card as {run.out[-60:]!r}')
    image = run.image
    run = Run('b8script', b'\x04SQ.BAS\x0f', image)                     # B8Script has a folder of its own, and BASIC's file is not in it,
    if ok(run, 'B8Script on BASIC\'s file') and run.out != b'>\r\n' + row(b'SIEVE.B8S') + b'>SQ.BAS\r\nNo file\r\n>':
        fail(f'B8Script finds BASIC\'s file: {run.out[-80:]!r}')
    c = image                                            # and tools/card.py reads both
    if [(name, length) for _, name, length in c.files()] != [(b'SIEVE.B8S', len(text)), (b'SQ.BAS', len(listing))] \
            or c.read(b'SIEVE.B8S') != text or c.read(b'SQ.BAS') != listing:
        fail('tools/card.py does not read the card as the ROMs wrote it')
    c = cardfile.Card()                                                 # a card that tools/card.py made
    c.format()
    c.write(b'SQ.BAS', listing)
    c.write(b'SIEVE.B8S', text)
    run = Run('basic', b'LOAD "SQ"\rRUN\r', c)
    if ok(run, 'BASIC on a card from tools/card.py') and not run.out.endswith(b'RUN\r\n 1 \r\n 4 \r\n 9 \r\nOK\r\n'):
        fail(f'BASIC on a card from tools/card.py: {run.out[-60:]!r}')
    keys, want = b8_load(b'SIEVE')
    run = Run('b8script', keys, c)
    if ok(run, 'B8Script on a card from tools/card.py') and run.out != want(text):
        fail('B8Script on a card from tools/card.py: not the same text')

    # a full folder: 255 files. Another folder is as empty as it was
    for rom, folder, ending, new, old, kill, said in (
            ('b8script', 'B8S', b'.B8S', b8_save(b'7#\r\n', b'NEW'), b8_save(b'7#\r\n', b'N200'), b'N9\x0b', b'Card full\r\n>'),
            ('basic', 'BAS', b'.BAS', b'10 REM\rSAVE "NEW"\r', b'10 REM\rSAVE "N200"\r', b'KILL "N9"\r', b'?DF ERROR\r\nOK\r\n')):
        full = blank()
        for n in range(255):
            full.write(b'N%d' % n + ending, b'%d REM\r\n' % n)
        run = Run(rom, new, full)
        if ok(run, f'{rom}: a full folder') and (not run.out.endswith(said) or run.image != full):
            fail(f'{rom}: a new file in a full folder: {run.out[-30:]!r}')
        run = Run(rom, old, full)                                       # a file that is there can still be replaced
        if ok(run, f'{rom}: a full folder, an old name') and run.image.read(b'N200' + ending) == full.read(b'N200' + ending):
            fail(f'{rom}: a file in a full folder was not replaced')
        run = Run(rom, kill + new, full)                                # and with one taken off there is room for one
        if ok(run, f'{rom}: a full folder, less one') and len(run.image.files(folder)) != 255:
            fail(f'{rom}: a file taken out of a full folder did not make room')
        run = Run(rom, b'\x04' if rom == 'b8script' else b'FILES\r', full)
        if run.out.count(ending) != 255:
            fail(f'{rom} does not list 255 files')
        other, keys = ('basic', b'10 REM\rSAVE "NEW"\rFILES\r') if rom == 'b8script' else ('b8script', b8_save(b'7#\r\n', b'NEW') + b'\x04')
        run = Run(other, keys, full)
        if ok(run, f'{other} beside a full folder') and (ending in run.out or len(run.image.files()) != 256):
            fail(f'{other}: beside a full folder of the other language it said {run.out[-60:]!r}')

    # a name that is there already: longer than before, and shorter
    long_text, short_text = b''.join(b'%d#\r\n' % n for n in range(400)), b'1#\r\n'
    image = blank()
    for what, t in (('first', text), ('longer', long_text), ('shorter', short_text)):
        run = Run('b8script', b8_save(t, b'SAME'), image)
        image = run.image
        keys, want = b8_load(b'SAME')
        run = Run('b8script', keys, image)
        if ok(run, f'the same name, {what}') and (run.out != want(t) or len(image.files()) != 1):
            fail(f'the same name, {what}: not what was saved last')
    image = blank()
    for what, count in (('first', 20), ('longer', 300), ('shorter', 2)):
        typed = b'NEW\r' + b''.join(b'%d PRINT %d\r' % (n, n) for n in range(1, count + 1))
        run = Run('basic', typed + b'SAVE "SAME"\rLIST\r', image)
        image, listing = run.image, basic_listing(run.out)
        run = Run('basic', b'LOAD "SAME"\rLIST\r', image)
        if ok(run, f'BASIC, the same name, {what}') and (basic_listing(run.out) != listing or len(image.files()) != 1):
            fail(f'BASIC, the same name, {what}: not what was saved last')

    # A card that is not ours: every command says so and stops, and not a byte of the card changes,
    # whatever is typed afterwards. Neither ROM can format: that is done once, from outside.
    rng = random.Random(2)
    camera = bytearray(rng.randbytes(40 * 512))
    camera[0:11] = b'\xEB\x58\x90MSDOS5.0'
    camera = bytes(camera)
    nearly = [b'B2' + camera[2:], b'A1' + camera[2:], b'b1' + camera[2:], b'1B' + camera[2:]]
    for rom, said, sessions in (('b8script', b'Not formatted\r\n>',
                                 [b'\x04', b8_save(text, b'A'), b'A\x0f', b'A\x0b']),
                                ('basic', b'?UC ERROR\r\nOK\r\n',
                                 [b'FILES\r', b'10 REM\rSAVE "A"\r', b'LOAD "A"\r', b'KILL "A"\r'])):
        for card, what in [(camera, 'a camera\'s card'), (None, 'an empty card')] + [(c, 'a card that is nearly ours') for c in nearly]:
            for keys in sessions:
                run = Run(rom, keys, card)
                if not ok(run, f'{rom}: {what}'):
                    continue
                if run.image != cardfile.Card(card or b'') or run.writes:
                    fail(f'{rom}: {what} was written to, by {keys[:12]!r}')
                if not run.out.endswith(said):
                    fail(f'{rom}: {what}, {keys[:12]!r}: it said {run.out[-30:]!r}')
        for keys in sessions:                                           # and no answer makes it format
            for answer in (b'Y', b'y', b'Y\r', b'N\r', b'\r', b' '):
                run = Run(rom, keys + answer + keys, camera)
                if ok(run, f'{rom}: a camera\'s card, and {answer!r}') and (run.image != cardfile.Card(camera) or run.writes):
                    fail(f'{rom}: a card that is not ours was written to, by {keys[:12]!r} and {answer!r}')
    run = Run('basic', b'10 FILES\rRUN\r', camera)                      # in BASIC it is an error like any other
    if ok(run, 'BASIC: a camera\'s card, in a program') and not run.out.endswith(b'?UC ERROR IN 10\r\nOK\r\n'):
        fail(f'BASIC: FILES in a program, on a card that is not ours: {run.out[-40:]!r}')
    # What does format: FORMAT.BAS, and tools/EMPTY.IMG written over the card's start
    format_bas = open(os.path.join(places.programs('basic'), 'FORMAT.BAS'), 'rb').read()
    empty_img = cardfile.Card.load(os.path.join(HERE, 'EMPTY.IMG.xz'))
    if empty_img != blank():
        fail('tools/EMPTY.IMG.xz is not what card.py make gives')
    for what, formatted in (('FORMAT.BAS', Run('basic', format_bas + b'RUN\rY\r', camera).image), ('tools/EMPTY.IMG.xz', empty_img)):
        run = Run('b8script', b8_save(text, b'A') + b'\x04', formatted)
        if ok(run, f'B8Script on a card that {what} formatted') and not run.out.endswith(b'>\r\n' + row(b'A.B8S') + b'>'):
            fail(f'B8Script on a card that {what} formatted: {run.out[-40:]!r}')
        run = Run('basic', b'10 REM\rSAVE "B"\rFILES\r', run.image)
        if ok(run, f'BASIC on a card that {what} formatted') and not run.out.endswith(b'FILES\r\n' + row(b'B.BAS') + b'OK\r\n'):
            fail(f'BASIC on a card that {what} formatted: {run.out[-40:]!r}')
    print('  one card in both ROMs and tools/card.py, a full directory, a name that is there, a card that is not ours')


def keys():
    """Keys typed while the card works, on the UART that takes time: 640 steps a character."""
    print('keys:')
    harness_vmh11.build()
    image_in, image_out = os.path.join(TMP, 'k.img'), os.path.join(TMP, 'k2.img')
    for rom, first, ahead, want in have((('b8script', b'\x12' + b'"0123456789"$\r\n' * 300 + b'\x1aBIG\x13', b' 3 4+#\r', b'\r\n7\x1b[?25h\r\n>'),
                                    ('basic', b''.join(b'%d PRINT "0123456789"\r' % n for n in range(1, 200)) + b'SAVE "BIG"\r', b'PRINT 3+4\r', b'\r\n 7 \r\nOK\r\n'))):
        for extra in ('0', '8'):
            blank().save(image_in)
            bursts = b''.join(len(b).to_bytes(2, 'big') + b for b in (first + ahead,))
            env = dict(os.environ, MODEL_CARD=image_in, MODEL_CARD_OUT=image_out, MODEL_QUIET='60000000')
            p = subprocess.run([harness_vmh11.MODEL, 'bursts', places.rom(rom + '.bin'), '640', extra],
                               input=bursts, capture_output=True, env=env)
            lost = p.stderr.decode().split('\n')[-1]
            c = cardfile.Card(open(image_out, 'rb').read())
            if lost != '0' or b'card:' in p.stderr or not p.stdout.endswith(want) or len(c.files()) != 1:
                fail(f'{rom}: keys typed while the card works, {extra} extra: {lost} lost, {p.stdout[-40:]!r} {p.stderr[:80]!r}')
    print('  a line typed while a program is saved is not lost, and runs when the card is done')


def pdp8():
    """tools/card.py and the PDP-8's two drives. That the ROM reads them there is tools/test_pdp8.py's to show."""
    print('PDP-8:')
    tool = [sys.executable, os.path.join(ROOT, 'tools', 'card.py')]
    with tempfile.TemporaryDirectory() as d:
        image, back = os.path.join(d, 'card.img'), os.path.join(d, 'back.rk05')
        disk = os.path.join(ROOT, 'banks', 'computers', 'pdp8', 'software', 'os8.rk05.gz')
        run = lambda *a: subprocess.run(tool + list(a), capture_output=True, text=True)
        bad = os.path.join(d, 'bad.rk05')
        open(bad, 'wb').write(bytes(6496 * 512 + 1))
        whole = gzip.open(disk).read().ljust(6496 * 512, b'\0')
        for name in ('OS8-0:', 'os8-1:'):
            if run('add', image, name, disk).returncode or run('take', image, name, back).returncode or open(back, 'rb').read().ljust(6496 * 512, b'\0') != whole:
                fail(f'{name} does not give back what it was given')
        listing = run('list', image).stdout
        if listing.count('a PDP-8 disk, 93 files') != 2:
            fail('the list says ' + listing)
        for first in (491520, 499712):                                  # where the ROM looks
            with open(image, 'rb') as f:
                f.seek(first * 512)
                if f.read(6496 * 512).ljust(6496 * 512, b'\0') != whole:
                    fail(f'the disk is not at sector {first}')
        if not run('add', image, 'OS8-0:', bad).returncode:
            fail('a disk that is too big was taken')
        if run('del', image, 'OS8-0:').returncode or not run('take', image, 'OS8-0:', back).returncode or run('take', image, 'OS8-1:', back).returncode:
            fail('del OS8-0: does not clear that drive alone')
    print('  drives OS8-0: and OS8-1: hold a disk where the ROM looks for it, give it back, and are cleared one at a time')


def main():
    args = sys.argv[1:]
    clone = args[args.index('--clone') + 1] if '--clone' in args else None
    for path in ('../../B8Script', '../../b8script'):
        if clone is None and os.path.isdir(os.path.join(HERE, path)):
            clone = os.path.join(HERE, path)
    names = [a for a in args if a in ('driver', 'b8s', 'basic', 'both', 'keys', 'pdp8')] or ['driver', 'b8s', 'basic', 'both', 'keys', 'pdp8']
    for name in names:
        if name == 'b8s' and not clone:
            sys.exit('b8s needs a clone of B8Script: give its path with --clone')
        {'driver': driver, 'b8s': lambda: b8s(clone), 'basic': basic, 'both': lambda: both(clone), 'keys': keys, 'pdp8': pdp8}[name]()
    print('PASS' if not fails else f'{fails} FAILED')
    sys.exit(1 if fails else 0)


if __name__ == '__main__':
    main()
