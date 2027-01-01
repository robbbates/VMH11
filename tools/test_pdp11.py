#!/usr/bin/env python3
"""The PDP-11/40 in its ROM bank: pdp11.bin in the machine's model, held to a second PDP-11 in C, and to SIMH's.

    python3 tools/test_pdp11.py                every test: about a minute
    python3 tools/test_pdp11.py NAME ...       some of them: their names are at the end of this file. They run side by side
    python3 tools/test_pdp11.py fuzz N         the random instructions, N million of them on each of four seeds
    python3 tools/test_pdp11.py speed          how long each job of the session takes
    python3 tools/test_pdp11.py clock          what T_TICK, T_SECT and T_WAIT in pdp11.asm should be, and how right Unix's
                                               clock is with what they are. For after the ROM was made faster or slower
    python3 tools/test_pdp11.py simh PROGRAM   what SIMH's PDP-11, that program, prints for the same session and for
                                               devices.s: is it what the tests expect?

It needs a C compiler. tools/pdp11_bench.c runs the ROM: it compares registers, flags and stores with the reference's
(tools/pdp11_ref.h) at every instruction.

MINI-UNIX IS NOT IN THIS REPOSITORY. banks/computers/pdp11/README.md says why, and where to get it. The tests that
want it look for tape1.bin, and one for tape2.bin and tape3.bin, in banks/computers/pdp11/ext/, which git does not see, or in the folder $MINIUNIX. Without
it they are left out, and the last line says which.
"""
import difflib
import hashlib
import json
import os
import re
import struct
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import asm11                                            # noqa: E402
import places                                           # noqa: E402
import rk05                                             # noqa: E402
import steps                                            # noqa: E402

HOME = places.folder('pdp11')
B = os.path.join(HOME, 'build')
EXT = os.environ.get('MINIUNIX', os.path.join(HOME, 'ext'))
ROM = places.rom('pdp11.bin')
STEP = 1 / 7372800              # seconds
PASSED, LEFT_OUT = [], []
FUZZ = 1                        # million instructions on each seed


def setup():
    os.makedirs(B, exist_ok=True)
    bench, source = os.path.join(B, 'bench'), os.path.join(HERE, 'pdp11_bench.c')
    parts = (source, os.path.join(HERE, 'pdp11_ref.h'), os.path.join(HERE, 'model.c'), steps.write_header())
    if not os.path.exists(bench) or os.path.getmtime(bench) < max(map(os.path.getmtime, parts)):
        subprocess.run(['cc', '-O3', '-w', '-o', bench, source], check=True)
    config(ROM[:-4])


def config(rom):
    """The ROM's names, for the bench: beside it, or in build/ if it is the ROM itself."""
    names = json.load(open(rom + '.json'))['symbols']
    open(cfg(rom), 'w').write(''.join(f'{k}={v}\n' for k, v in names.items()))


def cfg(rom):
    return os.path.join(B, 'rom.cfg') if rom == ROM[:-4] else rom + '.cfg'


def bench(*args, env=None, rom=ROM[:-4]):
    run = subprocess.run([os.path.join(B, 'bench'), args[0], rom + '.bin', cfg(rom), *args[1:]], capture_output=True,
                         env=dict(os.environ, **(env or {})))
    return run.returncode, run.stdout.decode('latin-1'), run.stderr.decode('latin-1')


def say(name, text):
    print(f'{name:10}{text}', flush=True)
    PASSED.append(name)


def at_once(do, what):
    """Do each of these, as many at a time as there are processors. What each gives, in the same order."""
    with ThreadPoolExecutor(os.cpu_count()) as pool:
        return list(pool.map(do, what))


# ---------------------------------------------------------------- a disk, and somebody at the terminal
def card(path, *disks):
    """A card's image with these on drives 0, 1 ...: only what is written is in the file, the rest is a hole."""
    with open(path, 'wb') as f:
        for d, image in enumerate(disks):
            f.seek((rk05.FIRST + d * rk05.APART) * 512)
            f.write(image)
        f.truncate((rk05.FIRST + rk05.DRIVES * rk05.APART) * 512)


def drive(path, d):
    with open(path, 'rb') as f:
        f.seek((rk05.FIRST + d * rk05.APART) * 512)
        return f.read(rk05.SECTORS * 512)


def run(name, script, *disks, card2=None, allow=(), env=None, bench=bench):
    """The machine from power on, with these disks, and script typed at it: see run_script in pdp11_bench.c. What was printed, what
    the bench counted, and the card after it. The card says what the ROM did wrong to it: allow is what may be said"""
    at = lambda end: os.path.join(B, name + end)
    card(at('.img'), *disks)
    open(at('.txt'), 'w').write(script)
    env = dict(MODEL_CARD=at('.img'), MODEL_CARD_OUT=at('.out.img'), **(env or {}))
    if card2:
        env['MODEL_CARD2'] = at('.2.img')
        card(at('.2.img'), *card2)
    rc, text, err = bench('run', at('.txt'), env=env)
    said = [line for line in err.splitlines() if line.startswith('card: ') and 'things wrong' not in line]
    assert all(any(a in line for a in allow) for line in said), text[-2000:] + err
    assert rc == 0 or said and 'WRONG' not in err and 'fault' not in err, text[-2000:] + err
    return text, err, at('.out.img')


def program(name):
    return asm11.assemble(open(os.path.join(places.programs('pdp11'), name)).read())


class LeftOut(Exception):
    pass


def unix(tape=1):
    """MINI-UNIX's first disk as it comes from the archive, or another: 2 is sources, 3 the manual."""
    path = os.path.join(EXT, f'tape{tape}.bin')
    if not os.path.exists(path):
        raise LeftOut()
    return open(path, 'rb').read()


# The session: for each job, what is typed and what is waited for before the next. The first two bring Unix up
LOGIN = [('boot', [('', '@'), (r'rkmx\r', 'login: ')]), ('login', [(r'root\r', '# ')])]
SESSION = LOGIN + [
    ('ls', [(r'ls\r', '# ')]),
    ('ls -l /bin', [(r'ls -l /bin\r', '# ')]),
    ('(a file)', [(r'ed /usr/sys/dev/kl.c\r', '1834'), (r'101,$d\rw /tmp/f\r', '1656'), (r'q\r', '# ')]),
    ('ed', [(r'ed /tmp/f\r', '1656'), (r'1,$p\r', r'klrbuf;\r\n\taddr->klrcsr =| RDRENB;'), (r'1,$s/e/E/\rg/int/p\r', 'c, *addr;'), (r'w\r', '1656'),
            (r'q\r', '# ')]),
    ('(hello.c)', [(r'ed\r', '\\n'), (r'a\rmain()\r{\r', '{'), (r'\tprintf("hello, world\\n");\r}\r.\rw hello.c\r', '38'),
                   (r'q\r', '# ')]),
    ('cc hello.c', [(r'cc hello.c\r', '# ')]),
    ('a.out', [(r'a.out\r', '# ')]),
    ('date', [(r'date\r', '# ')]),
    ('sync', [(r'sync\r', '# ')]),
    ('cat', [(r'cat /tmp/f\r', '# ')]),
    ('cat >', [(r'cat /tmp/f >/tmp/g\r', '# ')]),
    ('sleep 10', [(r'sleep 10\r', '# ')])]

# The two other disks, one after the other on /mnt, and three programs that work with decimal numbers. This PDP-11 has no floating point, so
# each such instruction traps, and a library that the program brings does it
DISKS = LOGIN + [
    ('sources', [(r'/etc/mount /dev/rk1 /mnt\r', '# '), (r'ls /mnt\r', '# '), (r'cat /mnt/s1/echo.c\r', '# '),
                 (r'cp /mnt/s1/echo.c /mnt/new.c\r', '# '), (r'cmp /mnt/s1/echo.c /mnt/new.c\r', '# '), (r'/etc/umount /dev/rk1\r', '# '),
                 (r'icheck /dev/rk1\r', '# ')]),
    ('manual', [(r'/etc/mknod /dev/rk2 b 0 2\r', '# '), (r'/etc/mount /dev/rk2 /mnt\r', '# '), (r'/etc/mount /dev/rk1 /tmp\r', '# '),
                (r'nroff /mnt/man/man0/naa /mnt/man/man1/cat.1\r', '# '), (r'/etc/umount /dev/rk2\r', '# ')]),
    ('bas', [(r'bas\r', '\\n'), (r'10 for i=1 5\r20 print i " " i/7 " " exp(i) " " sin(i) " " sqr(i)\r30 next\rrun\r', '2.236067977e0'),
             (r'done\r', '# ')]),
    ('dc', [(r'dc\r20k 2v p 1 3/ p 2 200^ p q\r', '# ')]),
    ('cc -f', [(r'ed\r', '\\n'), (r'a\rdouble sqrt(), exp(), atan();\rmain()\r{\r', '{'),
               (r'double x; int i;\rfor (i = 1; i < 6; i++) {\rx = i;\r', 'x = i;'),
               (r'printf("%d %f %e\\n", i, sqrt(x), exp(x) / 3.0);\r}\rprintf("%f\\n", 4.0 * atan(1.0));\r}\r.\rw d.c\r', '\\n174'),
               (r'q\r', '# '), (r'cc -f d.c\r', '# '), (r'a.out\r', '# ')])]


def typed(jobs):
    out = ''
    for name, pairs in jobs:
        out += f'job {name}\n'
        for keys, answer in pairs:
            out += (f'type {keys}\n' if keys else '') + f'wait {answer}\n'
    return out


def simh(jobs, disk, more=''):
    """The same for SIMH's PDP-11, as its own script. more: lines to attach other disks."""
    quoted = lambda t: t.replace('"', r'\"').replace('%', '%%')         # (% is for a script's own arguments)
    out = f'set cpu 11/40\nset cpu nommu\nset cpu 56k\nset tto 7b\nset noverify\natt rk0 {disk}\n{more}'
    first = True
    for _, pairs in jobs:
        for keys, answer in pairs:
            out += f'expect "{quoted(answer)}"\n'
            out += f'send after=200000 delay=100000 "{quoted(keys)}"\n' if keys else ''
            out += 'boot rk0\n' if first else 'continue\n'
            first = False
    return out + 'exit\n'


def screen(text):
    """What a session printed, from MINI-UNIX's @ on, and without the time of day."""
    text = text.split('Goodbye')[0]                  # (SIMH says that at the end)
    return re.sub(r'\d\d:\d\d:\d\d', 'HH:MM:SS', text[text.index('@'):]).replace('\0', '').rstrip()


# What SIMH's 11/40 prints for SESSION. It has some of Unix's own source in it, so only its sum is here:
# "test_pdp11.py simh" makes it again, and leaves the text in ext/screen.txt
SCREEN = '0725f3482792ee1a47abdae32626da160af36aa29fdd036b9e1a6659fbebd558'
DISKS_SCREEN = '3bcb23df4a8315ba6d5389cd9699c8b3f45d9a59f417e9a4cc44ddda96c382b3'      # and for DISKS: ext/disks.txt


# ---------------------------------------------------------------- the tests
def fuzz():
    """Instructions made up at random, with registers and memory made up at random."""
    def one(seed):
        rc, out, err = bench('fuzz', str(seed), str(int(FUZZ * 1e6)))
        assert rc == 0, f'seed {seed}:\n{out[-3000:]}{err[-2000:]}'
        return (out + err).strip().splitlines()[-1]
    lines = at_once(one, range(1, 5))
    say('fuzz', f'{4 * FUZZ} million: ' + lines[0].split(',', 1)[1].strip())


def plain():
    """The same ROM without its option CLEARS, so that every instruction of Unix's loop that clears memory is done by itself: random
    instructions, that loop often among them, and the session. (See CLRL in pdp11.asm. The option is on in pdp11.bin.)"""
    os.makedirs(os.path.join(B, 'plain'), exist_ok=True)
    name = os.path.join(B, 'plain', 'pdp11')
    done = subprocess.run([sys.executable, os.path.join(HERE, 'asm.py'), ROM[:-4] + '.asm', '--name', name, '--set', 'STDISK', '--set', 'STWAITS'], capture_output=True, text=True)
    assert done.returncode == 0, done.stdout + done.stderr
    config(name)
    own = lambda *a, **k: bench(*a, rom=name, **k)
    rc, out, err = own('fuzz', '9', str(int(FUZZ * 1e6)))
    assert rc == 0, out[-3000:] + err[-2000:]
    text, err, _ = run('plain', typed(SESSION) + 'type sync\\r\nwait # \npass 10\n', unix(), bench=own)
    assert hashlib.sha256(screen(text[:text.rindex('sync')]).encode('latin-1')).hexdigest() == SCREEN
    say('plain', err.splitlines()[-1])


def hello():
    """A program of our own prints a line and stops. A key, and the ROM starts it again."""
    text, err, _ = run('hello', 'wait HALT\npass 1\ntype x\nwait HALT 0000\npass 1\n', program('hello.s'))
    assert text.count('A PDP-11 on eleven chips\r\n') == 2 and text.count('HALT 0000') == 2, text
    say('hello', err.splitlines()[-1])


def devices():
    """Every register of every device, the traps, the interrupts and their order: programs/devices.s, whose lines are what
    SIMH's 11/40 prints."""
    text, err, out = run('devices', DEVICES, *[program('devices.s')] + [b''] * 3)
    want = open(os.path.join(places.programs('pdp11'), 'devices.txt')).read()
    same(want, text[text.index('reset'):text.index('end') + 5].replace('\r', ''))
    say('devices', err.splitlines()[-1])


DEVICES = 'wait key?\npass 3\ntype k\nwait key? key?\ntype xy\nwait end\npass 1\n'


def same(want, got):
    if want != got:
        raise AssertionError('\n'.join(difflib.unified_diff(want.split('\n'), got.split('\n'), 'SIMH', 'the ROM', lineterm='', n=1)))


def nodisk():
    """No card; a card with no disk on it; and a card put in after that."""
    text, _, _ = run('nodisk', 'pull\nwait No card\nput\npass 1\ntype x\nwait No disk\nswap\npass 1\ntype x\nwait HALT\n', card2=[program('hello.s')],
                     allow=['a command before command 0'])
    assert 'HALT' in text and 'eleven chips' in text, text
    say('nodisk', 'each says so, and a key tries again')


def as_simh(name, jobs, sum_, file, *disks):
    """These jobs, and is the screen SIMH's, character for character? What the bench counted, and the card afterwards."""
    text, err, out = run(name, typed(jobs) + 'type sync\\r\nwait # \npass 10\n', *disks)
    text = screen(text[:text.rindex('sync')])
    there = os.path.join(EXT, file)
    if hashlib.sha256(text.encode('latin-1')).hexdigest() != sum_:
        if os.path.exists(there):
            same(open(there, newline='').read(), text)
        raise AssertionError(f'the screen is not what SIMH prints. Make ext/{file} with "test_pdp11.py simh", to see where')
    for d in range(len(disks)):
        wrong = rk05.Unix(drive(out, d)).wrong()
        assert not wrong, f'drive {d}: {wrong}'
    say(name, err.splitlines()[-1])
    return out


def session():
    """MINI-UNIX from the archive's disk: login, ls, ed, cc, and what it compiled. The screen is SIMH's, character for character."""
    disk = rk05.Unix(drive(as_simh('session', SESSION, SCREEN, 'screen.txt', unix()), 0))
    assert b'rEgister int c' in disk.read(disk.find('/tmp/g')) and len(disk.read(disk.find('hello.c'))) == 38


def disks():
    """The disks with the sources and the manual, on drives 1 and 2, mount, and decimal numbers in BASIC, dc and C. SIMH's screen again."""
    out = as_simh('disks', DISKS, DISKS_SCREEN, 'disks.txt', unix(1), unix(2), unix(3))
    second = rk05.Unix(drive(out, 1))
    assert second.read(second.find('/new.c')) == second.read(second.find('/s1/echo.c'))


def full():
    """A file is written until the disk is full. MINI-UNIX says nothing (SIMH's does not either): the file ends where the disk did.
    After it is taken away all is as it was."""
    disk = unix()
    text, err, out = run('full', typed(LOGIN) + 'type cat /rkmx /hpmx /rpmx /mx >/tmp/a\\r\nwait # \n'
                         'type cat' + 8 * ' /tmp/a' + ' >/tmp/b\\r\nwait # \ntype ls -l /tmp\\r\nwait # \n'
                         'type rm /tmp/a /tmp/b\\r\nwait # \ntype sync\\r\nwait # \npass 20\n', disk)
    assert 'root    76376' in text and 'root   333312' in text, text[-1000:]
    after = rk05.Unix(drive(out, 0))
    assert not after.wrong(), after.wrong()
    assert abs(len(after.free()) - len(rk05.Unix(disk).free())) < 5, len(after.free())
    say('full', err.splitlines()[-1])


PULLED = ['a command before command 0',           # the ROM cannot know that the card was out,
          'let go in the middle of a byte']       #   and it was put back in the middle of one


def pulled():
    """The card is out for four seconds while Unix wants it. Unix tries each sector ten times, and gets over it."""
    text, err, out = run('pulled', typed(LOGIN) + 'pull\ntype date\\r\npass 40\nput\nwait 1976\nwait # \ntype sync\\r\nwait # \npass 20\n',
                         unix(), allow=PULLED)
    assert not rk05.Unix(drive(out, 0)).wrong()
    say('pulled', err.splitlines()[-1])


def gone():
    """The card is out for a minute. That is more than Unix can bear, for its programs were on it: it goes wild, or stops. The ROM
    does not: with the card back, a key or the reset button starts Unix again."""
    text, err, out = run('gone', typed(LOGIN) + 'pull\ntype date\\r\npass 600\nput\npass 50\nreset\n' + typed(LOGIN), unix(), allow=PULLED,
                         env=dict(PDP11_NOREF='1'))
    say('gone', err.splitlines()[-1])


def power():
    """A file is written, and sync. The power goes off and on: Unix starts again, and the file is there. And then the reset button."""
    text, err, out = run('power', typed(LOGIN) + 'type date >/when\\r\nwait # \ntype sync\\r\nwait # \npass 20\noff\n' + typed(LOGIN)
                         + 'type cat /when\\r\nwait 1976\nwait # \nreset\n' + typed(LOGIN), unix())
    disk = rk05.Unix(drive(out, 0))
    assert b'1976' in disk.read(disk.find('/when')) and text.count('login: ') == 3, text
    say('power', err.splitlines()[-1])


def cardtool():
    """tools/card.py puts a disk on a drive, lists it, and takes the same bytes off again. Our own files stay."""
    tool = lambda *a: subprocess.run([sys.executable, os.path.join(HERE, 'card.py'), *a], check=True, capture_output=True, text=True).stdout
    path, disk, back, note = (os.path.join(B, f) for f in ('cardtool.img', 'cardtool.rk', 'cardback.rk', 'NOTE.TXT'))
    for f in (path, back):
        if os.path.exists(f):
            os.remove(f)
    image = program('devices.s')
    open(disk, 'wb').write(image)
    open(note, 'w').write('HELLO\n')
    tool('make', path)
    tool('add', path, note)
    tool('add', path, 'RK0:', disk)
    tool('add', path, 'rk3:', disk)
    listed = tool('list', path)
    assert 'NOTE.TXT' in listed and 'RK0: a PDP-11 disk' in listed and 'RK3: ' in listed and 'RK1: ' not in listed, listed
    tool('take', path, 'RK3:', back)
    assert open(back, 'rb').read() == image.ljust(rk05.SECTORS * 512, b'\0')
    tool('del', path, 'RK0:')
    listed = tool('list', path)
    assert 'NOTE.TXT' in listed and 'RK0: ' not in listed and 'RK3: ' in listed, listed
    say('cardtool', 'on and off again')


# ---------------------------------------------------------------- not tests
def speed():
    """The jobs' seconds, on the model."""
    _, err, _ = run('speed', typed(SESSION), unix(), env=dict(PDP11_NOREF='1'))
    print('job            instructions   seconds  of them waiting   steps an instruction   sectors')
    for name, n, all_, idle, rd, wr in re.findall(r'job (.+): (\d+) instructions, (\d+) steps, (\d+) of them waiting, (\d+) sectors read, (\d+) written', err):
        n, all_, idle, card_ = int(n), int(all_), int(idle), int(rd) + int(wr)
        print(f'{name:12} {n:14,} {all_ * STEP:9.1f} {idle * STEP:16.1f} {(all_ - idle) / n:22.0f} {card_:9,}')
    PASSED.append('speed')


def clock():
    """The ROM has no clock to ask: it counts jumps back, sectors and turns of WAIT, and three numbers say how long each is. Here is
    how long they were, over the session. And then: what does Unix's own date say went by, and what was it?"""
    where, forms = (os.path.join(B, f) for f in ('clock.addr', 'clock.forms'))
    for path in (where, forms):
        if os.path.exists(path):
            os.remove(path)
    run('clock', typed(SESSION), unix(), env=dict(MODEL_PROFILE=where, PDP11_PROFILE=forms))
    names = json.load(open(ROM[:-4] + '.json'))['symbols']
    counts = open(where, 'rb').read()
    times = lambda name: struct.unpack_from('<Q', counts, 8 * (16384 + names[name]))[0]        # how often the ROM was there
    wait = disk = rest = 0
    for word, n, steps_, *_ in (line.split() for line in open(forms) if not line.startswith('job')):
        if int(word, 8) == 1:
            wait += int(steps_)
        elif int(n) and int(steps_) / int(n) >= 3000:       # it started the disk
            disk += int(steps_)
        else:
            rest += int(steps_)
    tick = 1 / 60 / STEP
    print(f'T_TICK should be {rest / times("TICKS") / tick * 65536:.0f}, T_SECT {disk / times("RKSTEP") / tick * 256:.0f}, '
          f'T_WAIT {wait / times("WAIT") / tick * 65536:.0f}')

    def one(job):
        i, command = job
        dates = [(name, [(typed_ + r'\r', '# ')]) for name, typed_ in (('1', 'date'), ('2', command), ('3', 'date'))]
        text, err, _ = run(f'clock{i}', typed(LOGIN + dates), unix(), env=dict(PDP11_NOREF='1'))
        a, b = [int(h) * 3600 + int(m) * 60 + int(s) for h, m, s in re.findall(r'(\d\d):(\d\d):(\d\d)', text)][-2:]
        took = dict(re.findall(r'job (\d): \d+ instructions, (\d+) steps', err))
        return f'{command:32} Unix says {b - a:3} seconds, and it took {(int(took["2"]) + int(took["3"])) * STEP:.0f}'
    print('\n'.join(at_once(one, enumerate(('sleep 60', 'cat /mx /mx >/tmp/a', 'ls -l /bin /usr/bin /lib', 'sum /mx /mx /mx /mx /mx /mx',
                                            'od /mx >/tmp/q', 'sort /usr/sys/dev/kl.c >/tmp/z')))))
    PASSED.append('clock')


def simh_run(simulator):
    """What the tests expect, made again on SIMH's PDP-11."""
    disk, ini = os.path.join(B, 'simh.rk'), os.path.join(B, 'simh.ini')

    def one(image, script):
        open(disk, 'wb').write(image.ljust(rk05.SECTORS * 512, b'\0'))
        open(ini, 'w').write(script)
        return subprocess.run([simulator, ini], stdin=subprocess.DEVNULL, capture_output=True).stdout.decode('latin-1')
    three = ''
    for d in (1, 2, 3):
        open(f'{disk}{d}', 'wb').write(bytes(rk05.SECTORS * 512))
        three += f'att rk{d} {disk}{d}\n'
    text = one(program('devices.s'), simh([('', [('', 'key?'), ('k', 'key? key?')])], disk).replace('expect', three + 'expect', 1)
               .replace('exit', 'send after=200000 delay=3000000 "xy"\ncontinue\nexit'))
    same(open(os.path.join(places.programs('pdp11'), 'devices.txt')).read(), text[text.index('reset'):text.index('end') + 5].replace('\r', ''))
    print('devices.txt is what SIMH prints')
    for d in (1, 2):
        open(f'{disk}{d}', 'wb').write(unix(d + 1).ljust(rk05.SECTORS * 512, b'\0'))
    for jobs, more, sum_, file in ((SESSION, '', SCREEN, 'screen.txt'), (DISKS, three, DISKS_SCREEN, 'disks.txt')):
        text = screen(one(unix(), simh(jobs, disk, more)))
        open(os.path.join(EXT, file), 'w', newline='').write(text)
        now = hashlib.sha256(text.encode('latin-1')).hexdigest()
        print(f'ext/{file}: {len(text):,} characters, {now}: ' + ('as expected' if now == sum_ else 'NOT what this file says'))


OWN = dict(disks=disks, session=session, full=full, power=power, pulled=pulled, gone=gone, plain=plain, fuzz=fuzz, hello=hello, devices=devices, nodisk=nodisk, cardtool=cardtool)

if __name__ == '__main__':
    args = sys.argv[1:]
    if args[:1] == ['fuzz'] and len(args) == 2:
        FUZZ = float(args.pop())
    setup()
    if args[:1] == ['simh']:
        simh_run(os.path.abspath(args[1]))
        sys.exit()

    def one(name):
        try:
            dict(OWN, speed=speed, clock=clock)[name]()
        except LeftOut:
            LEFT_OUT.append(name)
    at_once(one, args or list(OWN))
    print(f'{len(PASSED)} passed' + (f'. LEFT OUT, for MINI-UNIX is not in {os.path.relpath(EXT, ROOT)}: ' + ', '.join(LEFT_OUT) if LEFT_OUT else ''))
