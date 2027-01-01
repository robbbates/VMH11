#!/usr/bin/env python3
"""The tests of ROM bank 8, the 1802. They run side by side on a model of the machine in C, tools/elf_bench.c.

    python3 tools/test_elf.py                all of them: about a minute
    python3 tools/test_elf.py fuzz elfos     only these
    python3 tools/test_elf.py --programs     type our own programs for BASIC, Forth, Lisp and VTL2 in, let each language save its own, and keep those
                                             files in software/programs/saved/. tools/build_elfos.py puts them on Elf/OS's disk

fuzz     random programs, held after every instruction to a second 1802, tools/elf_ref.h
elf      the ELF by its keys: a program typed in, one instruction at a time, the lock, to the card and back; our programs; the same with the panel
games    each of the Studio II's games, some seconds of it played. In every frame all registers, all memory and the picture are held to a second
         machine that keeps time by itself: tools/elf_bench.c, p_frame. And how long a frame takes
elfos    Elf/OS as somebody would use it, with files read again after RESET, and its disk looked through afterwards
"""
import gzip
import json
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_elf                                        # noqa: E402
import elfos                                            # noqa: E402
import places                                           # noqa: E402
import steps                                            # noqa: E402

FOLDER = places.folder('elf')
BUILD = os.path.join(FOLDER, 'build')
PROGRAMS = os.path.join(places.ELF, 'programs')
SAVED = os.path.join(PROGRAMS, 'saved')
TEMP = tempfile.mkdtemp()
POOL = ThreadPoolExecutor(os.cpu_count())
CARD_MB = 0x0C0000 * 512                                # where Elf/OS's disk begins on a card: see docs/sd-card.md


def assemble(name, *switches):
    """The ROM, built for these tests: its image, and where everything stands in it"""
    out = os.path.join(BUILD, name)
    subprocess.run([sys.executable, os.path.join(HERE, 'asm.py'), os.path.join(FOLDER, 'elf.asm'), *switches, '--name', out], check=True, stdout=subprocess.DEVNULL)
    names = json.load(open(out + '.json'))['symbols']
    with open(out + '.cfg', 'w') as f:
        f.writelines(f'{k}={v}\n' for k, v in names.items())
    return out + '.bin', out + '.cfg'


def build():
    os.makedirs(BUILD, exist_ok=True)
    steps.write_header()
    bench = os.path.join(BUILD, 'bench')
    subprocess.run(['cc', '-O2', '-w', '-o', bench, os.path.join(HERE, 'elf_bench.c')], check=True)
    return bench


def typed(name):
    return open(os.path.join(PROGRAMS, name)).read()


def card(name, disk):
    """A card with Elf/OS's disk on it, and nothing else"""
    path = os.path.join(TEMP, name + '.img')
    with open(path, 'wb') as f:                         # (the front of it is a hole in the file, and takes no room)
        f.seek(CARD_MB)
        f.write(disk)
    return path


def session(bench, rom, name, text, disk, most=3_000_000_000):
    """Choose Elf/OS in the menu, and type text. Gives what was on the screen, and the disk as it is then"""
    text = '2' + text.replace('!reset\n', '!reset\n2')
    at = os.path.join(TEMP, name)
    with open(at + '.txt', 'wb') as f:
        f.write(text.encode('latin-1'))
    path, out = card(name, disk), at + '.out.img'
    env = dict(os.environ, MODEL_CARD=path, MODEL_CARD_OUT=out, ELF_MAX=str(most))
    r = subprocess.run([bench, 'run', *rom, at + '.txt'], env=env, capture_output=True)
    screen = r.stdout.decode('latin-1').replace('\r', '')
    assert r.returncode == 0 and b'out of time' not in r.stderr, (name, screen[-1500:], r.stderr[-500:])
    with open(out, 'rb') as f:
        f.seek(CARD_MB)
        now = f.read(len(disk)).ljust(len(disk), b'\0')
    os.remove(path)
    os.remove(out)
    return screen, now


def the_disk():
    return gzip.open(os.path.join(places.ELF, 'elfos.disk.gz')).read()


def expect(name, screen, *wanted):
    """Each of these has to be on the screen, one after the other"""
    at = 0
    for w in wanted:
        found = screen.find(w, at)
        assert found >= 0, f'{name}: not there, or not in this order: {w!r}\n{screen[at:][:2500]}'
        at = found + len(w)


# ---- fuzz
def fuzz(bench, count=1_000_000):
    rom = assemble('bare', '--set', 'BARE')
    jobs = [POOL.submit(subprocess.run, [bench, 'fuzz', *rom, str(seed), str(count), str(mode)], capture_output=True, text=True) for mode in (0, 1, 2) for seed in (1, 2)]
    for j in jobs:
        r = j.result()
        assert r.returncode == 0, r.stdout + r.stderr
        print('  ' + (r.stdout + r.stderr).strip().split('\n')[-1])


# ---- Elf/OS
def elf_os(bench, rom):
    disk = the_disk()
    assert not elfos.Disk(bytearray(disk)).check()
    jobs = {
        'files': ('ver\ndir\nmkdir mine\ncopy notice.txt mine/one\ncrc notice.txt\ncrc mine/one\nrename mine/one mine/two\ntype mine/two\n'
                  '!reset\ndir mine/\ndel mine/two\nrmdir mine\ndir\nfree\nnonsense\n',
                  ('Elf/OS', 'two', 'File not found')),
        'basic': ('basic\n' + typed('basic/primes.bas') + 'run\nsave "sieve"\nbye\n!reset\nbasic\nload "sieve"\nlist\nrun\nbye\ndir\n',
                  ('2 3 5 7 11 13 17 19', '97', '>list', '20 DIM P(100)', '2 3 5 7 11 13', 'sieve')),
        'ours': ('chdir /basic/\nbasic\nload "primes"\nrun\nnew\nload "lander"\nrun\n' + '0\n' * 11 + 'bye\n'
                 'chdir /forth/\nforth\nLOAD numbers\n48 36 GCD .\nTREE\nFIB\nBYE\n'
                 "chdir /lisp/\nlisp\nload lists\n(len '(a b c))\n(app '(a b) '(c d))\n(sum '(1 2 3 4))\n(last '(a b c d))\nbye\n"
                 'chdir /pilot/\npilot quiz.plt\n8\n16\nx\np\n'
                 'chdir /mouse/\nmouse squares.mou\nchdir /vtl2/\nvtl2\n<squares\n#=1\n*=0\n'
                 'chdir /asm/\nasm hello\nhello\nasm squares\nsquares\n',
                 ('89 97', 'crater', '12 ok', '*****************', '6765', '\n3\n', '(A B C D)', '\n10\n', '\nD\n', 'No. There are', 'Right: the one', '10 * 10 = 100',
                  '10 * 10 = 100', 'Hello from the 1802!', '64\n81\n100')),
        'edit': ('edit note.txt\ni\nthe first line\nthe second\n\x031,9p\n2ibetween\ns\nq\ntype note.txt\n!reset\ntype note.txt\n',
                 ('New file', '1:the first line', '2:the second', 'Ready', 'the first line\nbetween\nthe second', 'the first line\nbetween\nthe second')),
    }
    done = {n: POOL.submit(session, bench, rom, n, text, disk) for n, (text, _) in jobs.items()}
    for n, j in done.items():
        screen, now = j.result()
        expect(n, screen, *jobs[n][1])
        wrong = elfos.Disk(bytearray(now)).check()
        assert not wrong, (n, wrong)
        print(f'  elfos: {n}')


# ---- The ELF and the Studio II, by keys
FRAME = 7372800 / 60


def play(bench, rom, name, script, card, panel=False, times=None):
    """A script for elf_bench.c's `play`: key, hold, wait, panel, screen, mem, lit, reset, times. Gives what `mem` and `lit` printed, line by line, and the folder
    with the screens. times: the shortest and the longest that a frame may take on average, as a share of 1/60 second"""
    folder = os.path.join(TEMP, name)
    os.makedirs(folder, exist_ok=True)
    with open(folder + '.txt', 'w') as f:
        f.write(script.strip().replace('|', '\n') + '\n')
    env = dict(os.environ, MODEL_CARD=card, MODEL_CARD_OUT=folder + '.img')
    if panel:
        env['MODEL_PANEL'] = '1'
    r = subprocess.run([bench, 'play', *rom, folder + '.txt', folder], env=env, capture_output=True, text=True)
    if os.path.exists(folder + '.img'):
        os.remove(folder + '.img')
    assert r.returncode == 0 and 'WRONG' not in r.stderr, (name, r.stdout[-800:], r.stderr[-1500:])
    lines = r.stdout.strip().split('\n')
    took = [float(x) for x in re.findall(r'frames, (\d+) steps each', r.stdout)]
    if times:
        assert took and times[0] < took[-1] / FRAME < times[1], (name, 'a frame takes', took)
    return lines, folder, took[-1] / FRAME if took else 0, int(re.search(r'(\d+) with a picture', r.stdout + r.stderr)[1])


# What is played. \x1b[C and the like would do for the arrows, but a digit is the same on the left pad. The panel's keys are bits: 0 to 9 are the left pad
GAMES = {
    'ROCKS': 'key 5|hold 5 10|wait 60|hold 4 30|hold \\x20 20|hold 2 20|hold \\x20 20|screen a|times|hold 6 60|wait 100|screen b',
    'ROBOTS': 'key 5|hold 5 10|wait 60|hold 6 60|hold \\x20 10|screen a|times|hold 8 60|wait 60|screen b',
    'COMBAT': 'key 1|wait 20|key 6|wait 20|key v|wait 60|hold 6 20|hold \\x20 20|screen a|times|hold d 30|hold 2 60|hold 0 20|screen b',
    'HOCKEY': 'key 1|wait 30|key 8|wait 60|key \\x20|hold 2 20|screen a|times|wait 100|hold w 20|hold 8 30|wait 30|screen b',
    'INVADERS': 'hold 6 60|key \\x20|wait 30|screen a|times|key 0|wait 20|hold 4 60|screen b',
    'BUCKETS': 'key 0|wait 60|hold 6 60|screen a|times|hold 4 60|wait 30|screen b',
    'DOTEATER': 'key 0|wait 60|hold 4 60|screen a|times|hold \\x1b[A 60|hold 6 60|screen b',
    'FUELRUN': 'key 2|wait 60|key 6|hold 6 10|wait 60|hold \\x20 60|screen a|times|hold 2 60|hold 8 60|screen b',
}


def dots(folder, name):
    return open(os.path.join(folder, name + '.dots'), 'rb').read()


def studio(bench, rom):
    path = os.path.join(TEMP, 'games.img')
    build_elf.new_card().save(path)
    names = [n for n in build_elf.files() if n.endswith('.ST2')]
    assert sorted(GAMES) == sorted(n[:-4] for n in names)
    jobs = {(n, panel): POOL.submit(play, bench, rom, f'{n}-{panel}', f'key 3|wait 60|key {names.index(n + ".ST2"):X}|wait 90|{keys}|times', path, panel, (0.97, 1.05))
            for n, keys in GAMES.items() for panel in (False, True)}
    for (n, panel), j in jobs.items():
        _, folder, share, frames = j.result()
        assert frames > 200 and any(dots(folder, 'a')) and dots(folder, 'a') != dots(folder, 'b'), (n, frames)
        if not panel:
            print(f'  games: {n.lower()}, {frames} frames, each {share:.1%} of 1/60 second')
    os.remove(path)


def elf(bench, rom):
    names = {k: int(v, 0) for k, v in (line.strip().split('=') for line in open(rom[1]))}
    path = os.path.join(TEMP, 'elf.img')
    build_elf.new_card().save(path)
    ours = build_elf.files()
    order = [n for n in ours if n.endswith('.ELF')]
    cell = lambda n: f'mem {0xFE00 + names[n]:X} 1'
    load = lambda n: f'key 1|wait 60|key T|wait 90|key {order.index(n + ".ELF"):X}|wait 60|key G'
    jobs = {
        # typed in, run one instruction at a time, and at full speed. The lock: now nothing goes into memory. To the card, RESET, and back
        'keys': (f'key 1|wait 60|key L|wait 2|key 7B\\x0d7A\\x0d30\\x0d00\\x0d|wait 30|mem 0 5|key L|wait 5|key R|wait 5|{cell("QQ")}|key R|wait 10|{cell("QQ")}'
                 f'|key S|key L|key P|wait 10|key 55\\x0d|wait 20|mem 0 2|key P|wait 5|key WAGAIN\\x0d|wait 200|reset|wait 60|key 1|wait 60|mem 0 5|key T|wait 90|key 6|wait 60|mem 0 5'
                 '|key T|wait 90|key \\x1b|wait 30|key -|wait 10',
                 ['7B 7A 30 00 00', '01', '00', '7B 7A', '7B 7A 30 00 00', '7B 7A 30 00 00']),
        # the top line says what is going on. 64 5A 7B 30 03: the digits show 5A, and the lamp is on
        'front': (f'key 1|wait 60|key L64\\x0d5A\\x0d7B\\x0d30\\x0d03\\x0d|wait 60|key G|wait 20|screen run|{cell("DIGS")}|{cell("QQ")}|key S|wait 20|screen stop|key L|wait 20|screen load|key R|wait 20|screen step',
                  ['5A', '01']),
        'again': (load('ADD') + f'|wait 30|key 30\\x0d|wait 40|key 12\\x0d|wait 40|{cell("DIGS")}|{cell("QQ")}|key E0\\x0d|wait 40|{cell("DIGS")}|{cell("QQ")}', ['42', '00', '22', '01']),
        'count': (load('COUNT') + f'|wait 600|{cell("DIGS")}', [None]),
        # locked: the program cannot write either, as on an ELF, so it counts from 00 to 00
        'locked': (load('COUNT') + f'|key P|wait 300|{cell("DIGS")}|key P|wait 300|{cell("DIGS")}', ['00', None]),
        'catch': (load('CATCH') + f'|wait 100|key \\x0d|wait 60|{cell("DIGS")}', [None]),
        'blink': (load('BLINK') + f'|wait 40|{cell("QQ")}|wait 30|{cell("QQ")}|wait 30|{cell("QQ")}', [None, None, None]),
        'jupiter': (load('JUPITER') + f'|wait 30|screen a|{cell("DIGS")}|times|wait 60', ['42']),
        'ship': (load('SHIP') + '|wait 30|screen a|wait 1|screen b|times|wait 60|times', []),
        # the panel: L 7 B IN 3 8 IN, and then it runs. In its digits the last key pressed, and the lamp
        'panel': ('wait 60|panel 2 6|wait 60|' + ''.join(f'panel {1 << k:#x} 4|' for k in (17, 7, 11, 16, 3, 8, 16)) + 'wait 4|mem 0 2|lit', ['7B 38', None]),
    }
    done = {n: POOL.submit(play, bench, rom, 'elf-' + n, text, path, n == 'panel') for n, (text, _) in jobs.items()}
    for n, j in done.items():
        lines, folder, _, _ = j.result()
        lines = [x.strip() for x in lines if re.fullmatch(r'([0-9A-F]{2} ?)+', x.strip())]
        for got, want in zip(lines, jobs[n][1]):
            assert want is None or got == want, (n, lines, jobs[n][1])
        assert len(lines) == len(jobs[n][1]), (n, lines)
        if n == 'blink':
            assert len(set(lines)) == 2, (n, lines)     # (the lamp is not as it was 1/2 second before)
        if n == 'count':
            assert lines[0].isdigit() and lines[0] != '00', (n, lines)
        if n == 'front':
            for screen, word in (('run', b'RUN '), ('stop', b'STOP'), ('load', b'LOAD'), ('step', b'STOP')):
                sent = open(os.path.join(folder, screen + '.raw'), 'rb').read()
                assert sent.rpartition(b'\x1b[1;15H')[2][4:8] == word, (screen, word)
        if n == 'jupiter':
            assert dots(folder, 'a') == ours['JUPITER.ELF'][256:], n
        if n == 'ship':
            assert dots(folder, 'a')[:0xA0] == ours['SHIP.ELF'][:0xA0] and dots(folder, 'a') != dots(folder, 'b'), n
        print(f'  elf: {n}')
    os.remove(path)


# ---- Our own programs, as each language saves them
LANGUAGES = {'basic': ('basic', 'new\n', 'save "{}"\n', 'bye\n'), 'forth': ('forth', '', 'SAVE {}\n', 'BYE\n'), 'lisp': ('lisp', '', 'save {}\n', 'bye\n'),
             'vtl2': ('vtl2', '&=0\n', '>{}\n', '*=0\n')}


def save_programs(bench, rom):
    os.makedirs(SAVED, exist_ok=True)
    for folder, (command, new, save, bye) in LANGUAGES.items():
        names = sorted(os.listdir(os.path.join(PROGRAMS, folder)))
        text = ''.join(f'{command}\n' + typed(f'{folder}/{f}') + save.format(f.split('.')[0]) + bye for f in names)
        screen, now = session(bench, rom, 'save-' + folder, text, the_disk())
        disk = elfos.Disk(bytearray(now))
        for f in names:
            name = f.split('.')[0]
            there = {p.lower(): p for p, *_ in disk.walk()}
            path = there['/' + name]                    # (Forth and Lisp write the name in capitals, and want it so again)
            open(os.path.join(SAVED, folder + path.replace('/', '-')), 'wb').write(disk.read(path))
            print(f'{len(disk.read(path)):6} /{folder}{path}')


def main():
    args = sys.argv[1:]
    bench = build()
    rom = assemble('elf-os')
    if args == ['--programs']:
        return save_programs(bench, rom)
    for name, test in (('fuzz', lambda: fuzz(bench)), ('elf', lambda: elf(bench, rom)), ('games', lambda: studio(bench, rom)), ('elfos', lambda: elf_os(bench, rom))):
        if not args or name in args:
            test()
    print('the 1802: all right')


if __name__ == '__main__':
    main()
