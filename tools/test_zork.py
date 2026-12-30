#!/usr/bin/env python3
"""Zork in ROM bank 16: zork.bin in the machine's model, with its strict card.

    python3 tools/test_zork.py                everything, several tests at a time: about a minute
    python3 tools/test_zork.py NAME ...       some of the tests: their names are at the end of this file
    python3 tools/test_zork.py dreamhold      a whole game of version 8, held to Frotz: some minutes
    python3 tools/test_zork.py speed where bytes      the numbers in docs/zork.md

It needs a C compiler. Two things are fetched the first time, into banks/games/zork/stories/ext/, and not kept:
Frotz (gitlab.com/DavidGriffith/frotz), which is the other interpreter that the ROM is held
against; and Inform 6 (github.com/DavidKinder/Inform6), only if a test story's source in
banks/games/zork/stories/test/ is newer than the story. A test that cannot fetch what it needs says so and is
left out: it does not pass. CZECH, the Z-machine's own test story, is in banks/games/zork/stories/test/czech/ with
its licence, which lets it be passed on: it came from
ifarchive.org/if-archive/infocom/interpreters/tools/czech_0_8.zip.

Every run of the ROM is checked three ways. Each story instruction is held against a reference
Z-machine (tools/zork_bench.c says how): the PC, the stack, and all of the story's dynamic
memory. The text that the ROM sent to the terminal must be the text that Frotz prints for the
same keys, to the character: Frotz is given this ROM's random numbers, which is the one change
made to it, and its screen is 80 wide. And the card afterwards is taken apart with
tools/card.py.

"To the character" has four edges, which are how dumb Frotz prints its screen. Spaces at the
end of a line are not compared: it does not print them. Two empty lines or more are compared as
one: it prints one. The echo of what was typed is taken out of the ROM's text: it shows none.
And an empty line that the story prints first thing after a typed line is taken out too: it
shows the first line that has something on it.
"""
import concurrent.futures
import contextlib
import hashlib
import io
import json
import multiprocessing
import os
import re
import shutil
import struct
import subprocess
import sys
import tarfile
import tempfile
import unicodedata
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import card as cardfile                                 # noqa: E402
import places                                             # noqa: E402
import steps                                            # noqa: E402

Z = places.ZORK
B = os.path.join(Z, 'build')
EXT = os.path.join(Z, 'ext')
ROM = places.rom('zork')
SMALL = os.path.join(B, 'zork-small')
BENCH = os.path.join(B, 'zork_bench')
STEP = 1 / 7372800              # seconds
FROTZ = 'https://gitlab.com/DavidGriffith/frotz.git', '042d7bcadc1e2a8090cf737c841d8b7fc14b6eff'
INFORM = 'https://github.com/DavidKinder/Inform6', '4dc995bd02d9970f9523bd5bf168fb09a0c64a04'
INIT = '\x1b[2J\x1b[2;24r\x1b[24H'      # what the ROM sends to clear the screen
PASSED, LEFT_OUT = [], []


class Failed(Exception):
    pass


def fail(what):
    raise Failed(what)


def story(n):
    return open(os.path.join(Z, f'ZORK{n}.Z3'), 'rb').read()


def moves(n):
    return open(os.path.join(Z, 'moves', f'zork{n}.txt')).read().split('\n')[:-1]


def test_story():
    return open(os.path.join(Z, 'test', 'TEST.Z3'), 'rb').read()


# ---------------------------------------------------------------- what is built and fetched
def sh(*args, cwd=None, quiet=True):
    return subprocess.run(args, cwd=cwd, capture_output=quiet, text=True)


def built():
    """The bench, the ROM's names, and the ROM with next to no room for slots."""
    os.makedirs(B, exist_ok=True)
    src = os.path.join(HERE, 'zork_bench.c')
    needs = src, os.path.join(HERE, 'model.c'), steps.write_header()
    if not os.path.exists(BENCH) or os.path.getmtime(BENCH) < max(map(os.path.getmtime, needs)):
        done = sh('cc', '-O2', '-o', BENCH, src)
        if done.returncode:
            raise SystemExit(done.stderr)
    asm = places.rom('zork.asm')
    newest = max(map(os.path.getmtime, (asm, places.rom('sd.asm'), os.path.join(HERE, 'asm.py'))))
    if not os.path.exists(ROM + '.json') or os.path.getmtime(ROM + '.json') < newest:
        done = sh(sys.executable, os.path.join(HERE, 'asm.py'), asm)
        if done.returncode:
            raise SystemExit(done.stdout + done.stderr)
    if not os.path.exists(SMALL + '.json') or os.path.getmtime(SMALL + '.json') < newest:
        done = sh(sys.executable, os.path.join(HERE, 'asm.py'), asm, '--name', SMALL, '--set', 'SMALL')
        if done.returncode:
            raise SystemExit(done.stdout + done.stderr)
    for rom in (ROM, SMALL):
        cfg(rom)


def cfg(rom):
    """Two files for the bench: the ROM's names, and what the assembler worked out by itself, which the model
    watches (MODEL_WATCH in tools/model.c)."""
    made = json.load(open(rom + '.json'))
    names = made['symbols']
    want = 'KEY0 NEXT HALT DYN STKL STKH SPILL SPN FLAGAND FLAGOR PCX PCH PCL SP FB SEEDH SEEDL VERS LROW COL KC'.split()
    want += [k for k in names if re.fullmatch('NEXT[A-Z]', k)]          # the copies of NEXT
    with open(cfg_of(rom, '.cfg'), 'w') as f:
        f.write(''.join(f'{k}={names[k]}\n' for k in want))
    with open(cfg_of(rom, '.watch'), 'w') as f:
        f.write(''.join(line + '\n' for line in made['watch']))


def cfg_of(rom, what):
    return os.path.join(B, os.path.basename(rom) + what)


def cloned(name, source):
    """A clone of one commit, in banks/games/zork/stories/ext/. None if it cannot be fetched."""
    url, commit = source
    there = os.path.join(EXT, name)
    if not os.path.isdir(there):
        os.makedirs(EXT, exist_ok=True)
        if sh('git', 'clone', url, there).returncode or sh('git', 'checkout', '-q', commit, cwd=there).returncode:
            shutil.rmtree(there, ignore_errors=True)
            return None
    return there


def frotz():
    """dfrotz, with this ROM's random numbers. None if Frotz cannot be fetched or built.

    The change, all of it: its generator is a 16-bit xorshift (7, 9, 8) that starts at $2B67,
    and nothing stirs it, as nothing stirs the ROM's in the bench, where a key is always there
    when it is asked for."""
    there = cloned('frotz', FROTZ)
    if not there:
        return None
    exe = os.path.join(there, 'dfrotz')
    if not os.path.exists(exe):
        path = os.path.join(there, 'src', 'common', 'random.c')
        text = open(path).read()
        for old, new in (('static long A = 1;', 'static long A = 0x2B67;'),
                         ('A = os_random_seed();', ';'),
                         ('A = 0x015a4e35L * A + 1;\n\t\t\tresult = (A >> 16) & 0x7fff;',
                          'A &= 0xffff; A ^= (A << 7) & 0xffff; A ^= A >> 9; A ^= (A << 8) & 0xffff;\n\t\t\tresult = A & 0x7fff;')):
            if text.count(old) != 1:
                raise SystemExit(f'Frotz has changed: {path} has no "{old}"')
            text = text.replace(old, new)
        open(path, 'w').write(text)
        if sh('make', 'dumb', cwd=there).returncode or not os.path.exists(exe):
            return None
    return exe


def made(folder, source, out, *switches):
    """A story from its Inform source, if the source is the newer or the story is not there."""
    src, to = os.path.join(Z, 'test', folder, source), os.path.join(Z, 'test', folder, out)
    if os.path.exists(to) and os.path.getmtime(to) >= os.path.getmtime(src):
        return
    there = cloned('Inform6', INFORM)
    exe = there and os.path.join(there, 'inform')
    if there and not os.path.exists(exe):
        sh('sh', '-c', 'cc -O1 -w -o inform *.c', cwd=there)
    if not there or not os.path.exists(exe):
        raise SystemExit(f'banks/games/zork/stories/test/{folder}/{source} is newer than {out}, and Inform 6 cannot be fetched to make it again')
    done = sh(exe, '-v' + out[-1], *switches, source, out, cwd=os.path.dirname(src))         # (the version is the last character of its name)
    if done.returncode:
        raise SystemExit(done.stdout)


def inform_built():
    """banks/games/zork/stories/test/TEST.Z3 from TEST.INF, ALPHA.Z5 from ALPHA.INF, and CZECH's three stories from its source."""
    made('', 'TEST.INF', 'TEST.Z3', '-e', '$MAX_ABBREVS=8')
    made('', 'ALPHA.INF', 'ALPHA.Z5')
    for version in '358':
        made('czech', 'czech.inf', 'czech.z' + version, '-e')


# Stories that the tests play and that are not kept here, as their licences do not plainly let them be
# passed on: each is fetched the first time from the IF Archive, into banks/games/zork/stories/ext/stories/, and checked.
ARCHIVE = 'https://ifarchive.org/if-archive/'
FETCHED = {
    'dreamhold.z8': ('games/zcode/dreamhold.z8', '399dbfb92024d2a702029dd1921a1023569888941683d953d3755d6856ce2941'),
    'Dreamhold.zip': ('solutions/Dreamhold.zip', '901f309493655dd638585d7dc073a4d37d14099cebf5b4e170f978f48efb8e60'),
    'etude.tar.Z': ('infocom/interpreters/tools/etude.tar.Z', 'f49f31a345db477240c9be29d6015afc45a0b057bafcad09666ba6b068a0d56a'),
}


def fetched(name):
    """One of FETCHED, as bytes, or None if it cannot be fetched or is not the file it should be."""
    there = os.path.join(EXT, 'stories', name)
    if not os.path.exists(there):
        os.makedirs(os.path.dirname(there), exist_ok=True)
        sh('curl', '-s', '-f', '-o', there + '.part', ARCHIVE + FETCHED[name][0])
        if not os.path.exists(there + '.part'):
            return None
        os.replace(there + '.part', there)
    data = open(there, 'rb').read()
    return data if hashlib.sha256(data).hexdigest() == FETCHED[name][1] else None


def unpacked(archive, member):
    """A file out of a fetched .zip or .tar.Z, as bytes, or None."""
    data = fetched(archive)
    if data is None:
        return None
    if archive.endswith('.zip'):
        return zipfile.ZipFile(io.BytesIO(data)).read(member)
    done = subprocess.run(['gzip', '-d', '-c'], input=data, capture_output=True)          # (gzip reads compress's .Z)
    return tarfile.open(fileobj=io.BytesIO(done.stdout)).extractfile(member).read()


# ---------------------------------------------------------------- a session
class Script:
    """What is typed: at the ROM as keys, and at Frotz as lines."""

    def __init__(self, lines=()):
        self.keys, self.typed, self.lines = b'', [], b''
        for line in lines:
            self.line(line)

    def line(self, text, shown=None):
        """A line at the story's prompt. shown is what the ROM echoes, if keys were rubbed out."""
        self.keys += text.encode('latin1') + b'\r'
        self.typed.append(text if shown is None else shown)
        self.lines += (text if shown is None else shown).encode('latin1') + b'\n'
        return self

    def name(self, text, again=False):
        """A file's name, for save and restore. Frotz asks before it writes over a file."""
        self.keys += text.encode() + b'\r'
        self.lines += text.encode() + b'\n' + (b'y\n' if again else b'')
        return self

    def key(self, keys, lines=b''):
        """Keys that are not a line: a choice, a bench's mark."""
        self.keys += keys
        self.lines += lines
        return self


def image(files):
    c = cardfile.Card()
    c.format()
    for name, data in files:
        c.write(name.encode(), data)
    return c


class Run:
    """The ROM in the bench. files are the card's; check is the story to hold it against."""

    def __init__(self, name, script, files=None, check=None, rom=ROM, opts='', budget=None, card=None, seed=1, profile=None):
        self.name = name
        self.script = script
        base = os.path.join(B, name)
        env = dict(os.environ, MODEL_CARD_OUT=base + '.out.img', ZORK_SEED=str(seed), MODEL_CARD_COUNT='1', MODEL_WATCH=cfg_of(rom, '.watch'))
        if files is not None or card is not None:
            env['MODEL_CARD'] = base + '.img'
            with open(base + '.img', 'wb') as f:
                f.write((card or image(files)).image())
        else:
            env.pop('MODEL_CARD', None)
        if opts:
            env['MODEL_CARD_OPTS'] = opts
        if budget:
            env['ZORK_MAX'] = str(budget)
        if check:
            with open(base + '.z3', 'wb') as f:
                f.write(check)
        if profile:
            env['ZORK_PROFILE'] = profile
        done = subprocess.run([BENCH, 'rom', rom + '.bin', cfg_of(rom, '.cfg'), base + '.z3' if check else '-', base + '.json'],
                              input=script.keys, capture_output=True, env=env)
        self.out = done.stdout
        self.err = done.stderr.decode('latin1')
        self.rc = done.returncode
        if 'fault:' in self.err:                        # whatever the test is about
            fail(f'{name}: {self.err.strip()}')
        try:
            self.stats = json.load(open(base + '.json'))
        except (OSError, ValueError):
            self.stats = {}
        self.card = cardfile.Card(open(base + '.out.img', 'rb').read()) if os.path.exists(base + '.out.img') and 'MODEL_CARD' in env else None
        self.text, self.status = rom_text(self.out, script.typed)
        self.dumb = rom_text(self.out, script.typed, dumb=True)[0]

    def ok(self, ended='needkey', card_wrong=0):
        """It ran to where it should, the reference agreed at every instruction, and the card was driven by the rules."""
        if self.rc == 3:
            fail(f'{self.name}: {self.err.strip()}')
        if self.stats.get('ended') != ended:
            fail(f'{self.name}: it ended with "{self.stats.get("ended")}", not "{ended}"\n{self.err}\n...{self.out[-300:]!r}')
        if self.stats.get('wrong') or self.stats.get('cardwrong', 0) != card_wrong:
            fail(f'{self.name}: {self.err.strip()}')
        return self


def rom_text(out, typed, dumb=False):
    """The story's text from what the ROM sent to the terminal, and the status lines it drew.
    With dumb, empty lines that follow a typed line are left out, as dumb Frotz leaves them.

    Out come: the two clearings of the screen at the start, with the list of stories between
    them; each drawing of the status line; [MORE] and its rubbing out; and after a status line
    the echo of the line that was typed then, if that is what follows."""
    t = out.decode('latin1')
    first = t.find(INIT)
    second = t.find(INIT, first + 1)
    if second >= 0:
        t = t[second + len(INIT):]
    t = t.replace('[MORE]\r\x1b[K', '')
    status = []

    def keep(m):
        status.append(m[1])
        return '\0'
    t = re.sub(r'\x1b7\x1b\[H\x1b\[7m(.*?)\x1b\[m\x1b8', keep, t, flags=re.S)
    while re.search('[^\0\r\n\x08]\x08 \x08', t):         # what was rubbed out as it was typed
        t = re.sub('[^\0\r\n\x08]\x08 \x08', '', t)
    t = re.sub(r'File: [^\r]*\r\n', '', t)
    parts, n = t.split('\0'), 0
    for i in range(1, len(parts)):
        if n < len(typed) and parts[i].startswith(typed[n] + '\r\n'):
            parts[i] = parts[i][len(typed[n]) + 2:]
            n += 1
            while dumb and parts[i].startswith('\r\n'):
                parts[i] = parts[i][2:]
    return ''.join(parts).replace('\r\n', '\n'), status


def frotz_run(data, lines, args=()):
    exe = frotz()
    with tempfile.TemporaryDirectory() as there:
        with open(os.path.join(there, 'STORY.Z3'), 'wb') as f:
            f.write(data)
        done = subprocess.run([exe, '-m', '-w', '80', '-h', '255', '-Z', '0', *args, 'STORY.Z3'], input=lines, capture_output=True, cwd=there)
    return done.stdout.decode('latin1')


def frotz_text(data, script):
    """The story's text from dumb Frotz: with its top line hidden it prints nothing else,
    but for three lines at the start, what it asks about files, and EOT at the end."""
    t = frotz_run(data, script.lines, ('-r', 'ch1')).split('\n', 3)[3]
    t = re.sub(r'Please enter a filename \[[^\]]*\]: ', '', t)
    t = re.sub(r'Overwrite existing file\? ', '', t)
    return re.sub(r'\n*EOT\n*$', '', t)


def frotz_status(data, script):
    """The status lines that Frotz drew, each as (room, score or hour, moves or minutes)."""
    t = frotz_run(data, script.lines)
    return [(m[1].strip(), int(m[2]), int(m[3])) for m in re.finditer(r'(?:^>?|\]: ) (.*?) +Score: (-?\d+) +Moves: (-?\d+)$', t, re.M)]


def rom_status(run):
    out = []
    for s in run.status:
        m = re.fullmatch(r' (.*?) +Score: (-?\d+) +Moves: (-?\d+) *', s)
        if not m or len(s) != 80:
            fail(f'{run.name}: a status line is not 80 characters of room, score and moves: {s!r}')
        out.append((m[1], int(m[2]), int(m[3])))
    return out


def squeezed(seq):
    return [x for i, x in enumerate(seq) if i == 0 or x != seq[i - 1]]


def no_end_spaces(text):
    """As dumb Frotz prints: no spaces at the end of a line, and never two empty lines."""
    return re.sub(r'\n{3,}', '\n\n', '\n'.join(line.rstrip(' ') for line in text.split('\n')))


def same(name, got, want, what='Frotz'):
    got, want = no_end_spaces(got), no_end_spaces(want)
    if got == want:
        return len(got)
    i = next((i for i in range(min(len(got), len(want))) if got[i] != want[i]), min(len(got), len(want)))
    fail(f'{name}: the text is not {what}\'s, from character {i} of {len(got)} and {len(want)}:\n'
         f'  the ROM: {got[max(0, i - 200):i + 120]!r}\n  {what:>7}: {want[max(0, i - 200):i + 120]!r}')


def against_frotz(run, data, status=True):
    """The ROM's text is Frotz's, and so are its status lines."""
    if not frotz():
        LEFT_OUT.append(f'{run.name}: Frotz could not be fetched, so its text was not compared')
        return 0
    n = same(run.name, run.dumb, frotz_text(data, run.script))
    if status:
        ours, theirs = squeezed(rom_status(run)), squeezed(frotz_status(data, run.script))
        if ours != theirs:
            i = next((i for i in range(min(len(ours), len(theirs))) if ours[i] != theirs[i]), min(len(ours), len(theirs)))
            fail(f'{run.name}: status line {i} of {len(ours)} and {len(theirs)}: the ROM {ours[i:i + 1]}, Frotz {theirs[i:i + 1]}')
    return n


def passed(what):
    PASSED.append(what)
    print('ok   ', what, flush=True)


def seconds(steps):
    return steps * STEP


# ---------------------------------------------------------------- the tests
def game(n, rom=ROM, name=None):
    data = story(n)
    run = Run(name or f'zork{n}', Script(moves(n)), [(f'ZORK{n}.Z3', data)], check=data, rom=rom).ok()
    chars = against_frotz(run, data)
    turns = sorted(run.stats['turns'])
    return run, chars, turns


def test_zork1():
    run, chars, turns = game(1)
    if 'Your score is 350 (total of 350 points)' not in run.text or 'Inside the Barrow' not in run.text:
        fail('zork1: the game was not won')
    passed(f'Zork I, from the first move to the last: {len(moves(1))} moves, {run.stats["instructions"]:,} instructions that agree with '
           f'the reference, {chars:,} characters that are Frotz\'s. The usual turn {seconds(turns[len(turns) // 2]):.2f} s, the slowest {seconds(turns[-1]):.2f} s')


def test_zork2():
    run, chars, turns = game(2)
    if 'Your score would be 400 (total of 400 points)' not in run.text:
        fail('zork2: the game was not won')
    passed(f'Zork II, from the first move to the last: {len(moves(2))} moves, {run.stats["instructions"]:,} instructions, {chars:,} characters. '
           f'The usual turn {seconds(turns[len(turns) // 2]):.2f} s, the slowest {seconds(turns[-1]):.2f} s')


def test_zork3():
    run, chars, turns = game(3)
    if 'Your potential is 7 of a possible 7' not in run.text or 'Treasury of Zork' not in run.text:
        fail('zork3: the game was not won')
    passed(f'Zork III, from the first move to the last: {len(moves(3))} moves, {run.stats["instructions"]:,} instructions, {chars:,} characters. '
           f'The usual turn {seconds(turns[len(turns) // 2]):.2f} s, the slowest {seconds(turns[-1]):.2f} s')


def test_small():
    """With room for 9 slots, where the ROM as built has 98: sectors are thrown out all the time."""
    full = Run('small-full', Script(moves(1)), [('ZORK1.Z3', story(1))], check=story(1)).ok()
    run, chars, turns = game(1, rom=SMALL, name='small')
    same('small', run.text, full.text, 'the ROM with all its memory')
    if run.stats['read'] < 20 * full.stats['read']:
        fail(f'small: only {run.stats["read"]} sectors were read, against {full.stats["read"]}')
    def slots(rom):
        names = json.load(open(rom + '.json'))['symbols']
        return (names['CEND'] - names['DYN']) // 512 - (story(1)[14] // 2 + 1)
    passed(f'memory made small: Zork I with {slots(SMALL)} slots for the story in place of {slots(ROM)}. The same text, {run.stats["read"]:,} sectors read '
           f'in place of {full.stats["read"]}, the usual turn {seconds(turns[len(turns) // 2]):.2f} s and the slowest {seconds(turns[-1]):.2f} s')


TYPED = ['take the lantern', 'TAKE, the  LANTERNS. "x" mother-of-pearl', '   drop    3 42 o\'clock a.m north-east   ',
         'zzzzzzzzzzzz aaaaaa aaaaaaa $ve #rec q,q.q"q', 'one two three four five six seven eight nine ten',
         '.', ',,', 'lantern.lanterns,lanter', 'score', 'time', 'x' * 59, 'verify']


def test_instructions():
    """banks/games/zork/stories/test/TEST.Z3 does every instruction of version 3, and shows how typed lines are split into words."""
    inform_built()
    data = test_story()
    script = Script(TYPED + ['', 'quit'])
    run = Run('instructions', script, [('TEST.Z3', data)], check=data).ok('halt')
    chars = against_frotz(run, data, status=False)
    for want in ('The story is whole.', 'je with three and four: a c e f g', 'The end.'):
        if want not in run.text:
            fail(f'instructions: the text has no "{want}"')
    status = rom_status(run)
    if ('Test Chamber, a long-named and well-lit place', -5, 9999) not in status:
        fail(f'instructions: no status line with a score of -5 and 9999 moves: {status[-3:]}')
    noname = bytearray(data)                            # the ghost with a name of no words: it prints as nothing
    table = int.from_bytes(noname[10:12], 'big') + 62 + 9 * 10 + 7     # (Inform has four objects of its own first: the ghost is the eleventh)
    noname[int.from_bytes(noname[table:table + 2], 'big')] = 0
    ghost = Run('noname', Script(['', 'quit']), [('TEST.Z3', bytes(noname))], check=bytes(noname)).ok('halt')
    against_frotz(ghost, bytes(noname), status=False)
    if 'void (ghost)' not in run.text or 'void ()' not in ghost.text:
        fail('instructions: an object with no name')
    passed(f'every instruction of version 3 (TEST.Z3): {run.stats["instructions"]:,} instructions that agree with the reference, '
           f'{chars:,} characters that are Frotz\'s')


def test_keys():
    """Backspace and Delete rub out, Ctrl-C and its like do nothing, a line stops at what fits."""
    data = test_story()
    script = Script()
    script.key(b'tk\x08ake\x03 the\x7f\x7f\x7f\x7fthe l\x1b\x07antern\x08\x08\x08\x08\x08\x08\x08\x08\x08\x08\x08\x08\x08\x08\x08\x08\x08\x08\x08\x08\x08drop\r')
    script.typed.append('drop')
    script.key(b'\x08\x08\x08' + b'a' * 70 + b'\r')
    script.typed.append('a' * 59)
    script.line('beep').line('').line('quit')
    run = Run('keys', script, [('TEST.Z3', data)], check=data).ok('halt')
    if run.out.count(b'\x07') != 2:
        fail('keys: sound_effect 1 and 2 are a beep each, and 3 is none')
    for want in ('1 words: drop/4/1 [drop]', '1 words: aaaaaa/59/1\n[' + 'a' * 59 + ']'):
        if want not in run.text:
            fail(f'keys: the text has no "{want}"\n{run.text[-600:]}')
    passed('keys: Backspace and Delete rub out, to the start of the line and no further. Ctrl-C, Escape and the bell do nothing. '
           'A line stops at what the story has room for')


def test_more():
    """After 22 lines with no key it says [MORE] and waits, and the key is not the story's."""
    data = test_story()
    run = Run('more', Script(['', 'quit']), [('TEST.Z3', data)], check=data).ok('halt')
    t = run.out.decode('latin1')
    t = t[t.rfind(INIT) + len(INIT):]
    pages = t.split('[MORE]\r\x1b[K')
    if len(pages) < 10 or any(p.count('\n') != 22 for p in pages[:-1]):
        fail(f'more: the pages are {[p.count(chr(10)) for p in pages]} lines long')
    if run.stats['mores'] != len(pages) - 1:
        fail('more: the bench counted another number')
    passed(f'[MORE]: {len(pages) - 1} times in the test story, each after 22 lines, and the key that answers is not taken for the story\'s')


def test_save():
    """Zork I, saved and restored at many places, with the power off in between."""
    data = story(1)
    m = moves(1)
    script = Script()
    names = []
    at = 0
    for i, upto in enumerate((3, 20, 21, 60, 110, 111, 180, 260, 340, 420)):
        for line in m[at:upto]:
            script.line(line)
        at = upto
        names.append(f's{i}')
        script.line('save').name(names[-1])
    for back in (0, 3, 7, 9):                           # go back, look, play two moves that end badly or well, and come back to the last
        script.line('restore').name(names[back])
        script.line('look').line('inventory').line('score')
    script.line('restore').name('none')                 # no such file
    script.line('restore').name(names[9])
    for line in m[at:]:
        script.line(line)
    run = Run('save', script, [('ZORK1.Z3', data)], check=data).ok()
    chars = against_frotz(run, data)
    if 'Your score is 350 (total of 350 points)' not in run.text or run.text.count('Failed.') != 1:
        fail('save: the game was not won, or a save failed')
    files = dict((name, length) for _, name, length in run.card.files())
    want = 512 * (1 + (data[14] // 2 + 1))
    if any(files.get(f'{n}.SAV'.encode()) != want for n in names) or run.card.read(b'ZORK1.Z3') != data:
        fail(f'save: the card has {files}, and each saved game should be {want} bytes')
    passed(f'save and restore: Zork I saved at 10 places and restored at 5, and a file that is not there. {chars:,} characters that are Frotz\'s. '
           f'Each saved game is {want:,} bytes on the card, and the story is as it was')

    # the power goes off: the game is on the card. (The random numbers start again with the power,
    # so the moves after it are not the game that was being played: what is compared is what
    # the story says of itself just before each save and just after each restore.)
    ask = ['score', 'inventory', 'look']
    script = Script(m[:60] + ask).line('save').name('night')
    script.key(b'\xFF')
    script.line('restore').name('night')
    for line in ask + m[60:75] + ask:
        script.line(line)
    script.line('save').name('night')                   # over the file that is there
    script.key(b'\xFE')                                 # and the reset button
    script.line('restore').name('night')
    for line in ask + m[75:80]:
        script.line(line)
    off = Run('save-power', script, [('ZORK1.Z3', data)], check=data).ok()
    said = re.findall(r'>(Your score is .*?\n\n>You are carrying:.*?\n\n>[^>]*\n)\n>', off.text, re.S)
    said = [re.sub(r'in \d+ moves', '', text) for text in said]            # (looking about counts as moves)
    if len(said) != 4 or said[0] != said[1] or said[2] != said[3] or said[0] == said[2] or off.text.count('ZORK I: The Great') != 3:
        fail(f'save-power: what the story says before a save and after its restore: {said}')
    if [n for _, n, _ in off.card.files()] != [b'ZORK1.Z3', b'night.SAV']:
        fail(f'save-power: the card has {off.card.files()}')
    passed('the power off and on, and the reset button, each with a restore after it: the score, what is carried and the room are as they '
           'were when the game was saved, and a saved game is written over by the next of its name')


def test_restart():
    data = story(1)
    m = moves(1)
    script = Script(m[:25] + ['restart', 'y'] + m[:40] + ['restart', 'n', 'score', '$verify'])
    run = Run('restart', script, [('ZORK1.Z3', data)], check=data).ok()
    t = frotz_text(data, script) if frotz() else None
    if t is None:
        LEFT_OUT.append('restart: Frotz could not be fetched')
    else:
        same('restart', run.dumb.replace('Restarting.\n' + INIT, ''), t)       # (Frotz clears its screen before it shows that line)
    if run.text.count('ZORK I: The Great Underground Empire') != 2 or 'The disk is correct.' not in run.text:
        fail('restart: the story did not start twice, or its own check of the card failed')
    data = test_story()
    script = Script(['bump', 'bump', 'save']).name('one').line('deeper').line('bump').line('save').name('two')
    script.line('restart').line('bump').line('restore').name('one').line('bump').line('restore').name('two').line('').line('').line('quit')
    run = Run('restart-test', script, [('TEST.Z3', data)], check=data).ok('halt')
    said = re.findall(r'Saved, or restored: g is (\d+) at level (\d)\.', run.text)
    g = int(said[0][0]) if said else 0
    if said != [(str(g), '0'), (str(g + 1), '1'), (str(g), '0'), (str(g + 1), '1')] or run.text.count('Level 1 came back to level 0.') != 1:
        fail(f'restart-test: saved and restored {said}\n{run.text[-900:]}')
    passed('restart: Zork I starts again, and its own check of the card ($verify) says "The disk is correct." The test story restarts '
           'and is restored to a deeper stack and back')


def test_verify():
    """A story whose checksum is wrong: verify says no. And one that fills its 128K to the last byte."""
    data = bytearray(test_story())
    data[0x1C] ^= 0x40
    script = Script(['verify', '', 'quit'])
    run = Run('verify-wrong', script, [('TEST.Z3', bytes(data))], check=bytes(data)).ok('halt')
    if 'The story is not as it should be.' not in run.text:
        fail('verify-wrong: verify did not say no')
    data = bytearray(test_story())
    data[2 * int.from_bytes(data[0x1A:0x1C], 'big') - 1] ^= 1       # the last byte that is added up
    run = Run('verify-byte', script, [('TEST.Z3', bytes(data))], check=bytes(data)).ok('halt')
    if 'The story is not as it should be.' not in run.text:
        fail('verify-byte: verify did not say no')
    most = 2 * 65535                                    # a story's length is a word in its header, in words
    big = (bytearray(story(1)) + bytes(range(256)) * 200)[:most]       # Zork I, filled up
    big[0x1A:0x1C] = (len(big) // 2).to_bytes(2, 'big')
    big[0x1C:0x1E] = (sum(big[0x40:]) & 0xFFFF).to_bytes(2, 'big')
    script = Script(moves(1)[:12] + ['$verify', 'score'])
    run = Run('verify-big', script, [('BIG.Z3', bytes(big))], check=bytes(big)).ok()
    against_frotz(run, bytes(big))
    if 'The disk is correct.' not in run.text or run.card.read(b'BIG.Z3') != bytes(big) or run.card.files()[0][2] != most:
        fail('verify-big: the story of 128K is not whole')
    passed('verify: a story with a wrong checksum, and one with a wrong byte, are told so. A story of 131,070 bytes, the most there '
           f'can be, is read to its last byte: {run.stats["read"]} sectors')


def test_cards():
    """No card, a card with no story, a file that is no story, and a list to choose from."""
    data = story(1)
    wait = Script().key(b' ')
    run = Run('nocard', wait, None, budget=60_000_000)
    if not run.out.decode('latin1').endswith('No card') or run.stats['ended'] != 'needkey':
        fail(f'nocard: {run.out[-80:]!r}')
    run = Run('nocard-in', Script().key(b'\xF6 ').line('look'), [('ZORK1.Z3', data)], opts='out=1', check=data).ok()
    if 'No card' not in run.out.decode('latin1') or 'West of House' not in run.text:
        fail('nocard-in: with the card in and a key pressed, the story did not start')
    run = Run('nostory', wait, [('GAME.BAS', b'10 PRINT "HELLO"\r\n'), ('ZORK.SAV', bytes(1024))])
    if not run.out.decode('latin1').endswith('No story'):
        fail(f'nostory: {run.out[-80:]!r}')
    plain = cardfile.Card()                             # a card that was never formatted
    plain.put(0, b'\xEB\x58\x90MSDOS5.0' + bytes(500))
    run = Run('notours', wait, card=plain)
    if not run.out.decode('latin1').endswith('No card') or run.card.image() != plain.image():
        fail(f'notours: {run.out[-80:]!r}')
    for name, not_one in (('LETTER.Z3', b'Dear Robb,\r\n' * 100), ('FIVE.Z5', bytes([5]) + bytes(2000)), ('EMPTY.Z3', b'')):
        run = Run('notstory', wait, [(name, not_one)])
        if not run.out.decode('latin1').endswith('Not a story'):
            fail(f'notstory: {name}: {run.out[-80:]!r}')
    files = [('README.TXT', b'hello\r\n'), ('ZORK1.Z3', data), ('ZORK2.Z3', story(2)), ('GAME.BAS', b'10 END\r\n'), ('ZORK3.Z3', story(3)), ('test.z3', test_story())]
    script = Script().key(b'0\r5x2').line('look')
    run = Run('list', script, files, check=story(2)).ok()
    shown = run.out.decode('latin1').split(INIT)[1]
    if shown != '1 ZORK1.Z3\r\n2 ZORK2.Z3\r\n3 ZORK3.Z3\r\n4 test.z3\r\nWhich? ' or 'ZORK II: The Wizard of Frobozz' not in run.text:
        fail(f'list: {shown!r}')
    twelve = [(f'S{i}.Z3', test_story()) for i in range(12)]
    run = Run('list-twelve', Script().key(b'9').line('').line('quit'), twelve, check=test_story()).ok('halt')
    if run.out.decode('latin1').split(INIT)[1].count('\r\n') != 9:
        fail('list-twelve: more than nine stories were shown')
    passed('cards: with none, with one that is not ours, with no story on it, and with a file that is no story, it says so and waits. '
           'With a card put in, a key starts the story. Four stories are a list, and nine of twelve')


def test_pulled():
    """The card is taken out while a sector is read. It asks for the card, and the story goes on."""
    data = story(1)
    script = Script(moves(1)[:70])
    full = Run('pulled-full', script, [('ZORK1.Z3', data)], check=data, rom=SMALL).ok()
    clocks = int(re.search(r'card= \d+ read, \d+ written, (\d+) clocks', full.err)[1])
    asked = 0
    moments = [int(clocks * (i + 0.37) / 24) for i in range(24)]
    def pulled(at):
        return at, Run(f'pulled-{at}', script, [('ZORK1.Z3', data)], check=data, rom=SMALL, opts=f'pull={at},back={10 ** 12}')
    with concurrent.futures.ThreadPoolExecutor(3) as pool:      # (three at a time: the other tests are running too)
        runs = list(pool.map(pulled, moments))
    for at, run in runs:
        if run.rc == 3 or run.stats.get('ended') != 'needkey' or run.stats.get('wrong'):
            fail(f'pulled at clock {at}: {run.err.strip()}')
        t = run.out.decode('latin1')
        n = t.count('\r\nCard? ')
        if n == 0 and 'No card' not in t:
            fail(f'pulled at clock {at}: it never asked for the card')
        asked += n
        if n and 'No card' not in t:                    # it went on: the same game
            back = rom_text(run.out.replace(b'\r\nCard? \r\n', b''), script.typed)[0]
            if words(back) != words(full.text):
                fail(f'pulled at clock {at}: the game is not the same afterwards')
    passed(f'a card pulled out at {len(moments)} moments of 70 moves of Zork I, with memory made small: it says "Card?" and waits, '
           'and with the card back and a key pressed the game goes on as if nothing had been')

    script = Script(moves(1)[:30]).key(b'\xF7').line('save').name('gone').line('look').key(b'\xF6').line('save').name('back').line('restore').name('back').line('look')
    run = Run('pulled-save', script, [('ZORK1.Z3', data)], check=data)
    t = run.out.decode('latin1')
    if run.rc == 3 or run.stats.get('ended') != 'needkey' or 'Failed' not in t or [n for _, n, _ in run.card.files()] != [b'ZORK1.Z3', b'back.SAV']:
        fail(f'pulled-save: {run.err.strip()} {t[-400:]!r}')
    script = Script(moves(1)[:30]).key(b'\xF5').line('save').name('full').line('look').key(b'\xF4').line('save').name('full')
    run = Run('nowrite', script, [('ZORK1.Z3', data)], check=data)
    t = run.out.decode('latin1')
    if run.rc == 3 or t.count('Failed') != 1 or run.stats.get('ended') != 'needkey':
        fail(f'nowrite: {run.err.strip()} {t[-400:]!r}')
    full = image([('ZORK1.Z3', data)] + [(f'F{i}', b'x') for i in range(254)])
    run = Run('fullcard', Script(moves(1)[:5]).line('save').name('more').line('look'), card=full, check=data)
    if run.rc == 3 or 'Failed' not in run.out.decode('latin1') or len(run.card.files()) != 255 or not run.text.rstrip().endswith('>'):
        fail(f'fullcard: {run.err.strip()}')
    passed('saving with the card out, with a card that will not take a sector, and with a full card: "Failed", and the game goes on. '
           'With the card back, the next save works')


def words(text):
    return text.split()


def test_time():
    """A story that keeps the time: its status line shows it."""
    data = bytearray(test_story())
    data[1] |= 2
    script = Script(['time', 'score', '', 'quit'])
    run = Run('time', script, [('TEST.Z3', bytes(data))], check=bytes(data)).ok('halt')
    if not any(re.fullmatch(r' Test Chamber, a long-named and well-lit place +Time: 23:05 +', s) and len(s) == 80 for s in run.status):
        fail(f'time: no status line with 23:05: {run.status}')
    passed('a story that keeps the time: the status line says Time: 23:05')


def test_czech():
    """CZECH 0.8, by Amir Karger: the Z-machine's own test story. It tests itself, and says how many of its tests
    failed. Its text is held against Frotz's, and against the text that came with it, czech.out3, but for the
    lines where it says what the interpreter's header holds."""
    data = open(os.path.join(Z, 'test', 'czech', 'czech.z3'), 'rb').read()
    run = Run('czech', Script([]), [('CZECH.Z3', data)], check=data).ok('halt')
    m = re.search(r'Performed (\d+) tests\.\s*Passed: (\d+), Failed: (\d+), Print tests: (\d+)', run.text)
    if not m or m[3] != '0' or 'Didn\'t crash: hooray!' not in run.text:
        fail(f'czech: {run.text[-600:]}')
    def no_header(text):                                # (what an interpreter says of itself is its own)
        return re.sub(r'Header \(No tests\).*?(?=Print opcodes)', '', no_end_spaces(text), flags=re.S).strip()
    chars = len(no_header(run.text))
    if frotz():
        same('czech', no_header(run.dumb), no_header(frotz_text(data, run.script)))
    else:
        LEFT_OUT.append('czech: Frotz could not be fetched, so its text was not compared')
    same('czech', no_header(run.text), no_header(open(os.path.join(Z, 'test', 'czech', 'czech.out3')).read()), 'its own czech.out3')
    if 'standard' in run.text or not re.search(r'Flags on: *\n', run.text):         # (it claims no revision of the Standard: docs/zork.md says what it leaves out)
        fail(f'czech: the header is not as this interpreter should have it: {run.text[run.text.index("Header"):][:300]}')
    passed(f'CZECH, the Z-machine\'s own test story, version 3: {m[1]} tests, {m[2]} passed, {m[3]} failed, and its {m[4]} print tests '
           f'are as its own czech.out3 has them, and as Frotz prints them ({chars:,} characters). {run.stats["instructions"]:,} instructions agree with the reference')


# ---------------------------------------------------------------- versions 5 and 8
def on_card(name, data):
    """A story as tools/card.py puts it on a card: in parts of 128K, NAME.Z8, NAME.Z8B and on."""
    return cardfile.story_files(name, data)


def screen5(run):
    """The lower window's text from a run of a story of version 5 or 8, as dumb Frotz prints it.

    The ROM's text goes through a small terminal: it keeps the top of the scrolling region (ESC [ t ; b r)
    and the row the cursor is on (ESC [ r ; c H), and leaves out what is written above the region, which
    is the upper window. Dumb Frotz shows no upper window. Then what was typed comes out after each
    prompt, a > that is not one of two, and the empty lines after it, as rom_text takes them out for version 3."""
    t, out, top, row, i = run.text, [], 1, 24, 0
    while i < len(t):
        if t[i] == '\x1b':
            m = re.match(r'\x1b\[([0-9;]*)([A-Za-z])', t[i:]) or re.match(r'\x1b(.)', t[i:])
            if m.lastindex == 2 and m[2] == 'r':
                top = int(m[1].split(';')[0] or 1)
            elif m.lastindex == 2 and m[2] == 'H':
                row = int(m[1].split(';')[0] or 1)
            i += len(m[0])
            continue
        if row >= top:
            out.append(t[i])
        i += 1
    parts, n = ''.join(out).replace('[MORE]\r', '').replace('\r', '').split('>'), 0
    typed = run.script.typed
    for k in range(1, len(parts)):
        space = ' ' if parts[k].startswith(' ') else ''
        if n < len(typed) and parts[k - 1] != '' and parts[k].startswith(space + typed[n] + '\n'):       # (a prompt is one >, not >>)
            rest = parts[k][len(space) + len(typed[n]) + 1:]
            while rest.startswith('\n'):
                rest = rest[1:]
            parts[k] = space + rest
            n += 1
    return '>'.join(parts).lstrip('\n')


PLAIN = {'ä': 'ae', 'ö': 'oe', 'ü': 'ue', 'Ä': 'Ae', 'Ö': 'Oe', 'Ü': 'Ue', 'ß': 'ss', '»': '>>', '«': '<<', 'ø': 'o', 'Ø': 'O',
         'æ': 'ae', 'Æ': 'AE', 'þ': 'th', 'ð': 'th', 'Þ': 'Th', 'Ð': 'Th', '£': 'L', 'œ': 'oe', 'Œ': 'OE', '¡': '!', '¿': '?',
         '€': 'EUR', '–': '-', '—': '--', '‘': "'", '’': "'", '“': '"', '”': '"', '…': '...'}         # (as tools/zork_bench.c has them, PLAIN)


def frotz_text5(data, script, hide=1):
    """Dumb Frotz's text for a story of version 5 or 8, with each letter that is not plain written as the ROM
    writes it: an umlaut as the letter and e, ß as ss, and any other accent left off (zork.asm, V5TAB).
    hide is how many lines at the top of its screen dumb Frotz leaves out: the upper window's, for a story
    that has one."""
    t = frotz_run(data, script.lines, ('-r', f'ch{hide}')).split('\n', 3)[3]
    t = re.sub(r'Please enter a filename \[[^\]]*\]: ', '', t)
    t = re.sub(r'Overwrite existing file\? ', '', t)
    t = re.sub(r'\n*EOT\n*$', '', t).encode('latin1').decode('utf8', 'replace')
    t = ''.join(PLAIN.get(c, c) for c in t)
    return ''.join(c for c in unicodedata.normalize('NFKD', t) if not unicodedata.combining(c)).lstrip('\n')


def against_frotz5(run, data, cut=lambda text: text, hide=1):
    """The ROM's lower window is Frotz's text, to the character. cut takes out what the two may say differently."""
    if not frotz():
        LEFT_OUT.append(f'{run.name}: Frotz could not be fetched, so its text was not compared')
        return 0
    return same(run.name, cut(screen5(run)), cut(frotz_text5(data, run.script, hide)))


def test_czech5():
    """CZECH for versions 5 and 8, from the same source as version 3's, held against Frotz and against the
    texts that came with it, czech.out5 and czech.out8, but for what it says of the interpreter's header."""
    said = []
    for v in '58':
        data = open(os.path.join(Z, 'test', 'czech', 'czech.z' + v), 'rb').read()
        run = Run('czech' + v, Script([]), on_card('CZECH.Z' + v, data), check=data).ok('halt')
        m = re.search(r'Performed (\d+) tests\.\s*Passed: (\d+), Failed: (\d+), Print tests: (\d+)', run.text)
        if not m or m[3] != '0' or 'Didn\'t crash: hooray!' not in run.text:
            fail(f'czech{v}: {run.text[-600:]}')
        def no_header(text):
            return re.sub(r'Header \(No tests\).*?(?=Print opcodes)', '', no_end_spaces(text), flags=re.S).strip()
        against_frotz5(run, data, no_header, hide=0)              # (it has no upper window)
        same('czech' + v, no_header(screen5(run)), no_header(open(os.path.join(Z, 'test', 'czech', 'czech.out' + v)).read()), 'its own czech.out' + v)
        said.append(f'version {v}: {m[1]} tests, {m[2]} passed, {run.stats["instructions"]:,} instructions agree with the reference')
    passed(f'CZECH, {"; ".join(said)}. Its text is Frotz\'s and its own')


def test_alpha():
    """ALPHA, a story of our own: alphabets of its own (header word $34), the first two rows swapped about and
    accented letters in the third. What it prints and the word it reads in are Frotz's."""
    data = open(os.path.join(Z, 'test', 'ALPHA.Z5'), 'rb').read()
    said = []
    for word in ('lantern', 'quick', 'xyzzy'):
        run = Run('alpha-' + word, Script([word]), on_card('ALPHA.Z5', data), check=data).ok('halt')
        echo = f'Type a word: {word}\n'
        if echo not in screen5(run):
            fail(f'alpha: {word} was not echoed: {screen5(run)!r}')
        against_frotz5(run, data, lambda text: text.replace(echo, 'Type a word: '), hide=0)
        said.append(re.search(r'Type a word: (?:\w+\n)?(.*?)\n', screen5(run))[1])
    passed(f'ALPHA, a story with its own alphabets: its text is Frotz\'s, and of three words typed it says {said}')


def test_praxix():
    """Praxix, by Zarf and Dannii, a test of the Z-machine's instructions, typed "all". Its text is Frotz's but
    where the two are meant to differ, and once where Frotz leaves out an empty line:
    - Multi-level undo, which Praxix says the Standard does not ask for. The ROM keeps one game for UNDO, as
      the Standard asks; Frotz keeps many. So its two tests fail, and the summary at the end says so.
    - The tests of versions 1.1 and 1.2 of the Standard: the ROM's header says 1.0, Frotz's 1.1.
    - After its memory stream test, Praxix prints a new line and then ^, and Frotz shows one line end for the two."""
    data = open(os.path.join(Z, 'test', 'praxix', 'praxix.z5'), 'rb').read()
    run = Run('praxix', Script(['all']), on_card('PRAXIX.Z5', data), check=data).ok()
    text = screen5(run)
    if not text.rstrip().endswith('2 tests failed overall: multiundo (2).\n\n>') or 'First @restore_undo failed (value 0)!' not in text:
        fail(f'praxix: {text[-300:]!r}')
    def cut(text):
        text = re.sub(r'Multi-level undo:.*?\n\n(Indirect opcodes:)', r'\1', text, flags=re.S)
        text = re.sub(r'Z-Machine 1\.1 tests:.*', '', text, flags=re.S)
        return text.replace('120 56 57\n\nPassed.', '120 56 57\nPassed.')
    chars = against_frotz5(run, data, cut)
    tests = len(re.findall(r'^(?:Passed\.|\d+ tests failed\.)$', text, re.M))
    passed(f'Praxix, typed "all": {tests} groups of tests, and all pass but multi-level undo, which is not asked for. '
           f'{chars:,} characters are Frotz\'s. {run.stats["instructions"]:,} instructions agree with the reference')


def test_etude():
    """TerpEtude, by Andrew Plotkin, fetched: each of its tests that is the same on every interpreter, by its
    number at its menu. Its text is Frotz's. Left out: 3 and 4 show what the header claims, which is each
    interpreter's own; 10 and 11 are timed input, which this machine has not; 12 shows a line put in before
    it is typed, and the ROM shows the Enter that ends it, which dumb Frotz never shows; 14 is what is printed
    as the story stops, which is in the save test's quit."""
    data = unpacked('etude.tar.Z', 'etude/etude.z5')
    if data is None:
        LEFT_OUT.append('etude: TerpEtude could not be fetched from the IF Archive')
        return
    lines = {1: [''], 2: [''], 5: [''], 6: [''], 9: ['Hello World', '']}
    done = []
    for n, then in lines.items():
        script = Script([str(n)] + then).line('.')
        run = Run(f'etude{n}', script, on_card('ETUDE.Z5', data), check=data).ok('halt')
        against_frotz5(run, data)
        done.append(n)
    # 13, UNDO: the same up to its test of more than one UNDO, which the Standard does not ask for. The ROM keeps
    # one game for UNDO, as Frotz with -u 1 would; Frotz keeps many
    run = Run('etude13', Script(['13', '', '', '', '']), on_card('ETUDE.Z5', data), check=data).ok()
    if 'MultipleUndo> Second undo...\nUndo failed.' not in screen5(run):
        fail(f'etude13: {screen5(run)[-400:]!r}')
    against_frotz5(run, data, lambda text: text.split('MultipleUndo> Second undo...')[0])
    done.append(13)
    # 7 and 8 read single keys. Dumb Frotz takes each as a line, and shows none of the line ends that the story
    # prints just after the key: so they come out of the ROM's text, and only there
    for n, keys, prompt in ((7, b'15.', 'Accents'), (8, b'a\r.', 'AccentedInput')):
        script = Script([str(n)]).key(keys, b''.join(bytes([k]) + b'\n' if k != 13 else b'\n' for k in keys)).line('.')
        run = Run(f'etude{n}', script, on_card('ETUDE.Z5', data), check=data).ok('halt')
        against_frotz5(run, data, lambda text: re.sub(f'{prompt}> ?\n+', f'{prompt}> ', text))
        done.append(n)
    passed(f'TerpEtude, tests {", ".join(map(str, sorted(done)))}: each is Frotz\'s text, and the reference agrees with every instruction')


def dreamhold():
    """The Dreamhold, by Andrew Plotkin (version 8, release 5), and the moves of its standard walkthrough, which is
    in the public domain: (story, moves), fetched. None if they cannot be fetched."""
    data, walk = fetched('dreamhold.z8'), unpacked('Dreamhold.zip', 'Dreamhold-WalkthroughStandard.txt')
    if data is None or walk is None:
        LEFT_OUT.append('The Dreamhold or its walkthrough could not be fetched from the IF Archive')
        return None
    return data, walk.decode('latin1').replace('\r', '').rstrip('\n').split('\n')


def test_dreamhold():
    """The Dreamhold, its whole walkthrough: 438 moves, with UNDO, to its last ending. The reference agrees
    with every instruction, and the lower window's text is Frotz's to the character. It takes some minutes,
    so it is run only by its name: python3 tools/test_zork.py dreamhold"""
    got = dreamhold()
    if not got:
        return
    data, moves5 = got
    run = Run('dreamhold', Script(moves5), on_card('DREAM.Z8', data), check=data).ok()
    chars = against_frotz5(run, data)
    turns = sorted(run.stats['turns'])
    k = len(turns)
    passed(f'The Dreamhold, version 8, 386K in 3 parts: {len(moves5)} moves of its walkthrough to its last ending. {chars:,} characters are '
           f'Frotz\'s, and {run.stats["instructions"]:,} instructions agree with the reference. The usual turn {seconds(turns[k // 2]):.2f} s, '
           f'nine in ten under {seconds(turns[k * 9 // 10]):.2f} s, the slowest {seconds(turns[-1]):.2f} s; {run.stats["read"]:,} sectors read')


def said5(run, gone=False):
    """What a story of version 5 or 8 says to each typed line, as (line, reply): the line comes after the cursor's
    move to the lower window, and the reply runs to the next prompt."""
    text = run.text.replace('\nCard? \n', '') if gone else run.text     # (gone: without the ROM's asking for the card)
    return re.findall(r'\x1b\[24;2H([^\x1b\n]+)\n(.*?)\n\n>', text, re.S)


def test_save5():
    """The Dreamhold: saved, the power off, and restored, and it says the same of itself after as before. UNDO
    takes back one move, a second says it cannot, and so does one after the power is off."""
    got = dreamhold()
    if not got:
        return
    data, m = got
    files = on_card('DREAM.Z8', data)
    ask = ['score', 'inventory', 'look']
    script = Script(m[:40] + ask).line('save').name('night').key(b'\xFF').line('restore').name('night')
    for line in ask:
        script.line(line)
    run = Run('save5-power', script, files, check=data).ok()
    said = said5(run)
    names = [n.decode() for _, n, _ in run.card.files()]
    if 'night.SAV' not in names or ('save', 'Ok.') not in said or ('restore', 'Ok.') not in said:
        fail(f'save5-power: the card has {names}, and the story said {said[-8:]}')
    # (the first paragraph of each: after it come the story's random sights, and hints it gives once)
    first = lambda replies: [(line, reply.strip('\n').split('\n\n')[0]) for line, reply in replies]
    if first(said[-3:]) != first(said[-8:-5]):
        fail(f'save5-power: what the story says before the save is not what it says after the restore:\n{said[-8:-5]}\n{said[-3:]}')
    script = Script(m[:12] + ['look', 'undo', 'undo']).key(b'\xFF').line('undo')
    run = Run('save5-undo', script, files, check=data).ok()
    undos = [reply for line, reply in said5(run) if line == 'undo']
    if len(undos) != 3 or 'undone' not in undos[0] or any('undone' in u for u in undos[1:]):
        fail(f'save5-undo: {undos}')
    passed(f'The Dreamhold saved, the power off, and restored: {", ".join(ask)} say the same after. UNDO takes back one move; '
           f'a second says {undos[1].split(chr(10))[0]!r}, and one after the power is off {undos[2]!r}')


def flat(said):
    """Each command's reply with its lines joined: words and the spaces between them, not where lines break."""
    return [(command, ' '.join(reply.split())) for command, reply in said]


def test_pulled5():
    """The Dreamhold, and the card taken out at 12 moments of 30 moves: while a part of the
    story is read, and while UNDO is written each move. It asks for the card, and the story goes on as it was."""
    got = dreamhold()
    if not got:
        return
    data, m = got
    files, script = on_card('DREAM.Z8', data), Script(m[:30])
    full = Run('pulled5-full', script, files, check=data).ok()
    if len(said5(full)) != 30:
        fail(f'pulled5: the story did not take its 30 moves: {full.out[-300:]!r}')
    clocks = int(re.search(r'card= \d+ read, \d+ written, (\d+) clocks', full.err)[1])
    moments = [int(clocks * (i + 0.37) / 12) for i in range(12)]
    def pulled(at):
        opts = f'pull={at},back={10 ** 12}'
        run = Run(f'pulled5-{at}', script, files, check=data, opts=opts)
        # A card pulled while UNDO.UND is written makes that save_undo give 0, as a save with the card out says
        # "Failed": the reference, which has no card, gives 1 there. So the run is checked against the reference
        # up to that save_undo ($BE $09), and from there by its text alone
        pc = re.search(r'DIFFER.*?at \$([0-9A-F]{5}): code \$BE', run.err, re.S)
        if run.rc == 3 and pc and data[int(pc[1], 16) + 1] == 9:
            run = Run(f'pulled5-{at}', script, files, opts=opts)
            run.undo = True
        return at, run
    with concurrent.futures.ThreadPoolExecutor(3) as pool:
        runs = list(pool.map(pulled, moments))
    asked = 0
    for at, run in runs:
        if run.rc == 3 or run.stats.get('ended') != 'needkey' or run.stats.get('wrong'):
            fail(f'pulled5 at clock {at}: {run.err.strip()}')
        t = run.out.decode('latin1')
        n = t.count('\r\nCard? ')
        if n == 0 and 'No card' not in t:          # (before the story starts, it says "No card" and waits)
            fail(f'pulled5 at clock {at}: it never asked for the card')
        asked += n
        # (after "Card?" the text goes on at the start of a line, so its lines may break at other words)
        if n and flat(said5(run, gone=True)) != flat(said5(full)):
            fail(f'pulled5 at clock {at}: the game is not the same afterwards')
    undone = sum(getattr(run, 'undo', False) for at, run in runs)
    passed(f'The Dreamhold, the card pulled out at {len(moments)} moments of 30 moves: before the story '
           f'starts it says "No card", after it asks "Card?" ({asked} times), and with the card back the game goes on as if nothing had been'
           + (f'. {undone} of them came while UNDO.UND was written: that save_undo gave 0, and the text is the same' if undone else ''))


def test_cards5():
    """Stories of version 5 and 8 that cannot be played: a part not on the card, a part cut short, a story that
    changes more memory than there is room for, and one too long for its version. Each says so, and waits."""
    got = dreamhold()
    if not got:
        return
    data, m = got
    files = on_card('DREAM.Z8', data)
    wait = Script().key(b' ')
    said = {}
    for what, card in (('a part not on the card', files[:2]),
                       ('a part cut short', files[:2] + [(files[2][0], files[2][1][:5000])]),
                       ('too much memory that changes', on_card('BIG.Z8', data[:14] + bytes([196, 0]) + data[16:])),
                       ('version 6', on_card('SIX.Z8', bytes([6]) + data[1:]))):
        run = Run('cards5', wait, card)
        lines = re.findall(r"\x1b\[24H([^\x1b\r]+)", run.out.decode('latin1'))
        said[what] = next((l for l in lines if not re.match(r'\d ', l)), run.out[-200:])
    want = {'a part not on the card': 'Not on the card: DREAM.Z8C', 'a part cut short': 'Cut short: DREAM.Z8C',
            'too much memory that changes': 'Too big to play here', 'version 6': 'Not a story'}
    if said != want:
        fail(f'cards5: {said}')
    passed(f'stories of version 8 that cannot be played say so at once: {"; ".join(f"{k}, {v!r}" for k, v in said.items())}')


def test_others():
    """B8Script's, BASIC's and Lisp's ROMs with a story on the card: they name it, cannot load it, and leave it as it is.
    A file that one of them saves where a story was has a length of its own: they store a 0 in its third byte.
    A ROM that has not been built is left out, and it says so."""
    parts = ('B8Script', 'b8script', others_b8script), ('BASIC', 'basic', others_basic), ('Lisp', 'lisp', others_lisp)
    there = [os.path.exists(places.rom(rom + '.json')) for _, rom, _ in parts]
    data = story(1)
    before = image([('ZORK1.Z3', data), ('HELLO.BAS', b'10 PRINT "HELLO"\r\n'), ('HI.B8S', b'1 "hi\r\n')])
    done = []
    for (name, rom, part), built_ in zip(parts, there):
        if built_:
            part(data, before)
            done.append(name)
        else:
            LEFT_OUT.append(f'others: {name}. There is no {rom}.json: tools/build_roms.sh makes it')
    if done:
        passed(f'{" and ".join([", ".join(done[:-1])] * (len(done) > 1) + done[-1:])} with a story on the card: named, not loaded (its second byte is 0, which ends a load), '
               'and left byte for byte when another file is saved. A file that is saved in the entry of a story that was deleted has its own length')


def others_basic(data, before):
    import test_card
    run = test_card.Run('basic', b'FILES\rLOAD "HELLO"\rSAVE "COPY"\rLOAD "ZORK1.Z3"\rLIST\rFILES\r', image=before.image())
    after = cardfile.Card(run.image)
    if run.ended != 'needkey' or run.wrong or after.read(b'ZORK1.Z3') != data or after.files()[0] != (1, b'ZORK1.Z3', len(data)):
        fail(f'others: BASIC left {after.files()} {run.wrong}')
    if b'FILES\r\nZORK1.Z3\r\nHELLO.BAS\r\nHI.B8S\r\nCOPY.BAS\r\nOK' not in run.out or b'LOAD "ZORK1.Z3"\r\nOK\r\n\r\nOK\r\nLIST\r\nOK' not in run.out:
        fail(f'others: BASIC said {run.out!r}')
    # A file saved where a long one was must not keep the long one's third byte
    run = test_card.Run('basic', b'KILL "ZORK1.Z3"\r10 PRINT 1\rSAVE "NEW"\rNEW\rLOAD "NEW"\rLIST\r', image=before.image())
    after = cardfile.Card(run.image)
    if after.files()[0] != (1, b'NEW.BAS', 12) or not run.out.endswith(b'LIST\r\n10 PRINT 1\r\nOK\r\n'):
        fail(f'others: BASIC, saving where the story was, left {after.files()[0]} {run.out[-60:]!r}')


def others_b8script(data, before):
    import test_card
    run = test_card.Run('b8script', b'\x04ZORK1.Z3\x0f\x17COPY\x13\x04', image=before.image())
    after = cardfile.Card(run.image)
    if run.ended != 'needkey' or run.wrong or after.read(b'ZORK1.Z3') != data or [f[1] for f in after.files()] != [b'ZORK1.Z3', b'HELLO.BAS', b'HI.B8S', b'COPY.B8S']:
        fail(f'others: B8Script left {after.files()} {run.wrong}')
    if not run.out.startswith(b'>\r\nZORK1.Z3\r\nHELLO.BAS\r\nHI.B8S\r\n>ZORK1.Z3\r\n>\r\n\x03>'):
        fail(f'others: B8Script said {run.out!r}')
    run = test_card.Run('b8script', b'ZORK1.Z3\x0b\x121.\r\x1aNEW\x13\x04', image=before.image())
    after = cardfile.Card(run.image)
    if after.files()[0][:2] != (1, b'NEW.B8S') or not 0 < after.files()[0][2] < 100:
        fail(f'others: B8Script, saving where the story was, left {after.files()[0]} {run.out!r}')
    after.delete(b'NEW.B8S')
    after.write(b'AGAIN.BAS', b'10 END\r\n')
    if after.files()[0] != (1, b'AGAIN.BAS', 8):
        fail('others: tools/card.py does not clear the third byte')


def others_lisp(data, before):
    import harness_lisp
    open(os.path.join(B, 'others.img'), 'wb').write(image([('ZORK1.Z3', data), ('HI.LSP', b'(define hi 7)\r\n')]).image())
    said = harness_lisp.run(b'(files)\r(load "HI")\r(load "ZORK1.Z3")\rhi\r(define (sq x) (* x x))\r(save "COPY")\r(files)\r',
                            card=os.path.join(B, 'others.img'), card_out=os.path.join(B, 'others2.img'))
    after = cardfile.Card(open(os.path.join(B, 'others2.img'), 'rb').read())
    if harness_lisp.last['ended'] != 'needkey' or after.read(b'ZORK1.Z3') != data or [f[1] for f in after.files()] != [b'ZORK1.Z3', b'HI.LSP', b'COPY.LSP']:
        fail(f'others: Lisp left {after.files()}')
    if b'(files)\r\nZORK1.Z3\r\nHI.LSP\r\nnil\r\n' not in said or b'(load "ZORK1.Z3")\r\n> hi\r\n7\r\n' not in said or not said.endswith(b'ZORK1.Z3\r\nHI.LSP\r\nCOPY.LSP\r\nnil\r\n> '):
        fail(f'others: Lisp said {said[-300:]!r}')
    said = harness_lisp.run(b'(delete "ZORK1.Z3")\r(define (sq x) (* x x))\r(save "NEW")\r', card=os.path.join(B, 'others.img'), card_out=os.path.join(B, 'others2.img'))
    first = cardfile.Card(open(os.path.join(B, 'others2.img'), 'rb').read()).files()[0]
    if first[:2] != (1, b'NEW.LSP') or not 0 < first[2] < 100:
        fail(f'others: Lisp, saving where the story was, left {first}')


# ---------------------------------------------------------------- the numbers in docs/zork.md
def speed_of(n):
    data = story(n)
    return (Run(f'speed{n}', Script(moves(n)), [(f'ZORK{n}.Z3', data)], check=data).ok(),
            Run(f'start{n}', Script(), [(f'ZORK{n}.Z3', data)]).ok())


def speed():
    print('\nSpeed, from the model. A card\'s own time is not in these.')
    with concurrent.futures.ThreadPoolExecutor(3) as pool:
        runs = list(pool.map(speed_of, (1, 2, 3)))
    for n, (run, start) in enumerate(runs, 1):
        turns = sorted(run.stats['turns'])
        k = len(turns)
        print(f'  Zork {"I" * n}: reset to the first prompt {seconds(start.stats["steps"]):.2f} s. {k} turns: the usual {seconds(turns[k // 2]):.3f} s, '
              f'nine in ten under {seconds(turns[k * 9 // 10]):.3f} s, the slowest {seconds(turns[-1]):.3f} s. '
              f'{run.stats["instructions"]:,} instructions in {run.stats["steps"]:,} steps, {run.stats["steps"] / run.stats["instructions"]:.0f} each, the card\'s time with them. '
              f'{run.stats["read"]} sectors read, the stack {run.stats["stack"]} words at its deepest')
        slow = max(range(k), key=lambda i: run.stats['turns'][i])
        print(f'     the slowest: "{moves(n)[slow]}"')
    print(f'  The three games: {sum(run.stats["steps"] for run, _ in runs):,} steps')
    data = story(1)
    script = Script(moves(1)[:60]).line('save').name('t').line('restore').name('t')
    run = Run('speed-save', script, [('ZORK1.Z3', data)], check=data).ok()
    print(f'  save {seconds(run.stats["turns"][-3]):.2f} s, restore {seconds(run.stats["turns"][-1]):.2f} s (each with its name\'s Enter)')
    run = Run('speed-verify', Script(['$verify']), [('ZORK1.Z3', data)], check=data).ok()
    print(f'  $verify {seconds(run.stats["turns"][-1]):.2f} s')


def sections():
    """{label: the part of zork.asm it is in}. A part starts at a heading: a line of = signs,
    and the line after it up to its first colon or full stop. sd.asm is one part."""
    out, part, lines = {}, None, open(ROM + '.asm').read().split('\n')
    for n, line in enumerate(lines):
        if line.startswith('; =====') and n + 1 < len(lines) and lines[n + 1].startswith(';  ') and not lines[n + 1].startswith(';  Zork for'):
            part = re.split(r'[:.]', lines[n + 1][3:])[0].strip()
        m = re.match(r'(\w+):', line)
        if m and part:
            out[m[1]] = part
    for line in open(places.rom('sd.asm')):
        m = re.match(r'(\w+):', line)
        if m:
            out[m[1]] = 'The card, as B8Script and BASIC have it (sd.asm)'
    return out


def parts(cache={}):
    """(for every address of the ROM the part it belongs to, the parts in the source's order).
    A piece of the ROM starts with a label, wherever the assembler put it, and belongs to that label's part."""
    if cache:
        return cache['owner'], cache['order']
    j = json.load(open(ROM + '.json'))
    part = sections()
    at = sorted((v, k) for k, v in j['symbols'].items() if k in part and 0 <= v < 16384)
    owner, n, cur = [None] * 16384, 0, None
    for address, code, text, kind in j['listing']:
        for i in range(len(code)):
            while n < len(at) and at[n][0] <= address + i:
                cur = part[at[n][1]]
                n += 1
            owner[address + i] = 'Not used: what is left before a place that DISP can reach' if kind == 'pad' else cur
    order = list(dict.fromkeys(part.values())) + ['Not used: what is left before a place that DISP can reach']
    cache['owner'], cache['order'] = owner, order
    return owner, order


def profile_of(n):
    """How many steps each address of the ROM took in a whole game, and how often it was begun."""
    prof = os.path.join(B, f'profile{n}')
    if os.path.exists(prof):
        os.remove(prof)
    Run(f'where{n}', Script(moves(n)), [(f'ZORK{n}.Z3', story(n))], profile=prof).ok()
    counts = struct.unpack('<32769Q', open(prof, 'rb').read())
    return counts[:16384], counts[16384:32768]


def where():
    """Where the steps go, by part: from the bench's count of steps at every address of the ROM."""
    owner, order = parts()
    print('\nWhere the steps go')
    with concurrent.futures.ThreadPoolExecutor(3) as pool:
        games = list(pool.map(profile_of, (1, 2, 3)))
    for n, (steps, _) in enumerate(games, 1):
        total, by = sum(steps), {}
        for a, k in enumerate(steps):
            by[owner[a]] = by.get(owner[a], 0) + k
        print(f'  Zork {"I" * n}, all of it: {total:,} steps')
        for name in sorted(by, key=lambda name: -by[name]):
            if by[name]:
                print(f'    {100 * by[name] / total:5.1f}%  {name}')


def bytes_():
    owner, order = parts()
    used = len(json.load(open(ROM + '.json'))['rom'])
    count = {}
    for a in range(used):
        count[owner[a]] = count.get(owner[a], 0) + 1
    print(f'\nBytes, by part: {used:,} of 16,384, and {16384 - used:,} are free')
    for name in order:
        print(f'  {count.get(name, 0):5,}  {name}')


TESTS = [('zork1', test_zork1), ('zork2', test_zork2), ('zork3', test_zork3), ('instructions', test_instructions), ('czech', test_czech), ('czech5', test_czech5), ('alpha', test_alpha), ('praxix', test_praxix), ('etude', test_etude), ('save5', test_save5), ('cards5', test_cards5), ('pulled5', test_pulled5),
         ('keys', test_keys), ('more', test_more), ('save', test_save), ('restart', test_restart), ('verify', test_verify),
         ('cards', test_cards), ('pulled', test_pulled), ('small', test_small), ('time', test_time), ('others', test_others)]
WHOLE = {'dreamhold': test_dreamhold}            # (run only by name: each takes some minutes)
NUMBERS = {'speed': speed, 'where': where, 'bytes': bytes_}


def one(name):
    """One test, in a process of its own: (its name, what it printed, did it pass, what it left out)."""
    del LEFT_OUT[:]
    said, ok = io.StringIO(), True
    with contextlib.redirect_stdout(said):
        try:
            dict(TESTS, **WHOLE)[name]()
        except Failed as e:
            ok = False
            print('FAILED', e)
    return name, said.getvalue(), ok, LEFT_OUT[:]


def main(args):
    built()
    inform_built()
    known = dict(TESTS, **WHOLE)
    wanted = args or [name for name, _ in TESTS]
    bad = [name for name in wanted if name not in known and name not in NUMBERS]
    if bad:
        raise SystemExit(f'no test called {bad[0]}: there are {", ".join(known)}, and {", ".join(NUMBERS)} for the numbers')
    failed = []
    tests = [name for name in wanted if name in known]
    if tests:
        frotz()                                         # (fetched once, before the tests start side by side)
    tests.sort(key=lambda name: name not in ('pulled', 'small'))       # (the two longest first)
    with multiprocessing.Pool(min(len(tests), os.cpu_count() or 1) or 1) as pool:
        for name, said, ok, left in pool.imap_unordered(one, tests):
            print(said, end='', flush=True)
            PASSED.extend([name] * said.count('ok    '))
            LEFT_OUT.extend(left)
            if not ok:
                failed.append(name)
    for name in wanted:
        if name in NUMBERS:
            NUMBERS[name]()
    for line in LEFT_OUT:
        print('LEFT OUT', line)
    if failed:
        raise SystemExit(f'{len(failed)} failed: {" ".join(failed)}')
    if PASSED:
        print(f'{len(PASSED)} passed' + (f', {len(LEFT_OUT)} left out' if LEFT_OUT else ''))


if __name__ == '__main__':
    main(sys.argv[1:])
