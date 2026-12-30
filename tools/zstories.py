#!/usr/bin/env python3
"""Story files for Zork's ROM: what one is, whether it fits, and a count over many of them.

    python3 tools/zstories.py info FILE ...         each story: its version, release and serial, its length, how much
                                                    of it is dynamic memory, and whether Zork's ROM can play it
    python3 tools/zstories.py take FILE.zblorb OUT  the story out of a Blorb file, as OUT
    python3 tools/zstories.py count FOLDER          every story in the folder and the folders in it, counted by its
                                                    dynamic memory and its length: the table in notes/adventures-count.md
    python3 tools/zstories.py stack FOLDER [N]      the same stories, each played by Frotz for the opening and some
                                                    forty ordinary commands, to see how deep its stack goes. N at a time

A story file starts with a header of 64 bytes (the Z-Machine Standards Document, section 11):

    byte $00        the version: 3, 5 and 8 are what Zork's ROM plays
    bytes $02-$03   the release number, and bytes $12-$17 the serial, six characters: together they say which
                    story it is, and which issue of it
    bytes $0E-$0F   where static memory starts. Everything below that is dynamic memory: what the story may
                    change. The ROM keeps all of it in RAM, so this is the number that says whether a story fits
    bytes $1A-$1B   the file's length, divided by 2 in version 3, by 4 in version 5 and by 8 in version 8
    bytes $1C-$1D   what the bytes from $40 to the end add up to

A Blorb file (.zblorb, .zlb, .blb) is a story with its pictures and sounds in one file. It is an IFF file: "FORM",
a length, "IFRS", and then chunks, each with a name of four letters, a length of four bytes, and its bytes, filled
out to an even number. The chunk named "ZCOD" is the story.

"stack" needs the Frotz that tools/test_zork.py fetches. It builds a second one beside it, banks/games/zork/stories/ext/frotz-count,
which is changed in one way: at each instruction it notes how deep the stack is, and at the end it says so.
"""
import concurrent.futures
import json
import os
import shutil
import struct
import subprocess
import sys

import places

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

VERSIONS = 3, 5, 8                      # what Zork's ROM plays
LONGEST = {3: 128, 5: 256, 8: 512}      # how long a story of each version can be, in K (the Standard, section 1.1.4)
UNIT = {1: 2, 2: 2, 3: 2, 4: 4, 5: 4, 6: 8, 7: 8, 8: 8}     # what the header's length is counted in
STEPS = 16, 24, 32, 40, 48              # the count's rows: dynamic memory up to so many K


def story_of(data):
    """The story in a file's bytes: the bytes themselves, or the ZCOD chunk of a Blorb. None if there is none."""
    if data[:4] != b'FORM' or data[8:12] != b'IFRS':
        return data if data[:1] and data[0] in range(1, 9) else None
    at = 12
    while at + 8 <= len(data):
        name, length = data[at:at + 4], struct.unpack('>I', data[at + 4:at + 8])[0]
        if name == b'ZCOD':
            return data[at + 8:at + 8 + length]
        at += 8 + length + (length & 1)
    return None


def header(story):
    """What a story's header says, as a dict."""
    version = story[0]
    said = struct.unpack('>H', story[0x1A:0x1C])[0] * UNIT.get(version, 2)
    return {
        'version': version,
        'release': struct.unpack('>H', story[2:4])[0],
        'serial': ''.join(chr(c) if 32 < c < 127 else '?' for c in story[0x12:0x18]),
        'dynamic': struct.unpack('>H', story[0x0E:0x10])[0],
        'high': struct.unpack('>H', story[0x04:0x06])[0],
        'length': said or len(story),           # (an old story may not say how long it is)
        'checksum': struct.unpack('>H', story[0x1C:0x1E])[0],
        'flags1': story[1],
    }


def stories_in(folder):
    """Every story under a folder: (its path, its bytes), each issue once. A file that is no story is passed over."""
    seen = set()
    for there, _, names in sorted(os.walk(folder)):
        for name in sorted(names):
            path = os.path.join(there, name)
            try:
                story = story_of(open(path, 'rb').read())
            except OSError:
                continue
            if not story or len(story) < 64:
                continue
            h = header(story)
            key = h['version'], h['release'], h['serial'], h['checksum'], len(story)
            if key not in seen:
                seen.add(key)
                yield path, story


def k(n):
    return f'{n / 1024:.1f}K'


def verdict(h, length):
    """What Zork's ROM makes of a story, in its own words: 'plays', or why not. The room for dynamic memory is
    the ROM's own, ROOM and ROOM5 in zork.json, which tools/build_roms.sh writes."""
    if h['version'] not in VERSIONS:
        return 'Not a story: version 6 and the others are not played'
    most = LONGEST[h['version']] * 1024
    if length > most:
        return f'Not a story: version {h["version"]} is {most // 1024}K at the most'
    symbols = json.load(open(places.rom('zork.json')))['symbols']
    room = symbols['ROOM' if h['version'] == 3 else 'ROOM5']
    if h['dynamic'] > room:
        return f'Too big to play here: {h["dynamic"]:,} bytes of dynamic memory, and there is room for {room:,}'
    return 'plays'


def info(paths):
    print(f'{"file":32} {"version":>7} {"release":>7} {"serial":>7} {"length":>9} {"dynamic":>8}  Zork\'s ROM')
    for path in paths:
        story = story_of(open(path, 'rb').read())
        if not story or len(story) < 64:
            print(f'{os.path.basename(path):32} is not a story')
            continue
        h = header(story)
        print(f'{os.path.basename(path):32} {h["version"]:>7} {h["release"]:>7} {h["serial"]:>7} {h["length"]:>9,} {h["dynamic"]:>8,}  '
              + verdict(h, len(story)))


def take(source, out):
    story = story_of(open(source, 'rb').read())
    if not story:
        raise SystemExit(f'{source} has no story in it')
    open(out, 'wb').write(story)
    h = header(story)
    print(f'{out}: version {h["version"]}, {len(story):,} bytes')


def count(folder):
    """The table: for each version, how many stories have dynamic memory up to each step, and how long they are."""
    rows = {}
    for path, story in stories_in(folder):
        h = header(story)
        rows.setdefault(h['version'], []).append((h['dynamic'], len(story), path))
    print(f'{sum(map(len, rows.values())):,} stories, each issue counted once\n')
    heads = [f'to {s}K' for s in STEPS] + ['more']
    print('| Version | Stories | ' + ' | '.join(heads) + ' | Biggest dynamic memory | Longest file |')
    print('|---|---|' + '---|' * (len(heads) + 2))
    for version in sorted(rows):
        got = rows[version]
        cells, below = [], 0
        for s in STEPS:
            n = sum(1 for d, _, _ in got if d <= s * 1024)
            cells.append(n - below)
            below = n
        cells.append(len(got) - below)
        print(f'| {version} | {len(got):,} | ' + ' | '.join(f'{c:,}' for c in cells)
              + f' | {max(d for d, _, _ in got):,} | {max(n for _, n, _ in got):,} |')
    print()
    print('| Version | Stories | file to 128K | to 256K | to 384K | to 512K |')
    print('|---|---|---|---|---|---|')
    for version in sorted(rows):
        got = rows[version]
        cells, below = [], 0
        for s in 128, 256, 384, 512:
            n = sum(1 for _, n, _ in got if n <= s * 1024)
            cells.append(n - below)
            below = n
        print(f'| {version} | {len(got):,} | ' + ' | '.join(f'{c:,}' for c in cells) + ' |')
    print()
    for version in sorted(rows):
        got = sorted(rows[version], reverse=True)
        print(f'version {version}, the ten with the most dynamic memory:')
        for d, n, path in got[:10]:
            print(f'    {d:>7,}  of {n:>8,}  {os.path.relpath(path, folder)}')
    return rows


# ---------------------------------------------------------------- how deep the stack goes
COUNTED = '''
	{	/* tools/zstories.py: how deep the stack is, in words as Zork's ROM counts them: a call costs it 2, and Frotz 4 */
		static long deepest, frame, frames, begun;
		long now = (stack + STACK_SIZE - sp) - 2L * frame_count, own = (fp - sp) + 2;
		if (now > deepest) deepest = now;
		if (own > frame) frame = own;
		if (frame_count > frames) frames = frame_count;
		if (!begun++ || getenv("ZSTACK_NOW")) {
			FILE *f = fopen(getenv("ZSTACK") ? getenv("ZSTACK") : "zstack.txt", "w");
			if (f) { fprintf(f, "%ld %ld %ld\\n", deepest, frame, frames); fclose(f); }
		}
		zstack_deepest = deepest; zstack_frame = frame; zstack_frames = frames;
	}
'''
AT_END = '''
#include <stdio.h>
#include <stdlib.h>
long zstack_deepest, zstack_frame, zstack_frames;
static void zstack_say(void)
{
	FILE *f = fopen(getenv("ZSTACK") ? getenv("ZSTACK") : "zstack.txt", "w");
	if (f) { fprintf(f, "%ld %ld %ld\\n", zstack_deepest, zstack_frame, zstack_frames); fclose(f); }
}
'''

# What is typed at every story. Empty lines first, for a story that waits for a key before it starts.
TYPED = ['', '', '', 'look', 'inventory', 'examine me', 'north', 'south', 'east', 'west', 'up', 'down', 'in', 'out',
         'take all', 'drop all', 'wait', 'again', 'northeast', 'northwest', 'southeast', 'southwest', 'look under me',
         'open door', 'search', 'listen', 'smell', 'jump', 'sing', 'sleep', 'think', 'pray', 'wake up', 'yes', 'no',
         'help', 'about', 'hint', 'score', 'verbose', 'look', 'take everything', 'put all in me', 'ask me about me',
         'x all', 'undo', 'oops look', 'quit', 'y', 'y']


def counting_frotz():
    """dfrotz that says how deep the stack went. None if Frotz is not there to copy."""
    frotz = os.path.join(places.ZORK, 'ext', 'frotz')
    there = os.path.join(places.ZORK, 'ext', 'frotz-count')
    exe = os.path.join(there, 'dfrotz')
    if os.path.exists(exe):
        return exe
    if not os.path.isdir(frotz):
        return None
    shutil.rmtree(there, ignore_errors=True)
    shutil.copytree(frotz, there, ignore=shutil.ignore_patterns('*.o', '*.a', 'dfrotz', '.git'))
    path = os.path.join(there, 'src', 'common', 'process.c')
    text = open(path).read()
    for old, new in (('void interpret(void)\n{', AT_END + 'void interpret(void)\n{\n\tatexit(zstack_say);'),
                     ('\t\tzargc = 0;\n', '\t\tzargc = 0;\n' + COUNTED)):
        if text.count(old) != 1:
            raise SystemExit(f'Frotz has changed: {path} has no "{old}"')
        text = text.replace(old, new)
    open(path, 'w').write(text)
    made = os.path.join(there, 'src', 'common', 'defs.h')      # the Makefile writes this one, with the stack's size
    if os.path.exists(made):
        os.remove(made)
    # A stack that no story fills, so that none is stopped by it.
    subprocess.run(['make', 'dumb', 'STACK_SIZE=60000'], cwd=there, capture_output=True)
    return exe if os.path.exists(exe) else None


def stack_of(job):
    """(deepest, biggest frame, most frames) for one story with what is typed, or None if Frotz said nothing."""
    exe, path, story, typed, n = job
    there = os.path.join(places.ZORK, 'build', 'count', str(n))
    os.makedirs(there, exist_ok=True)
    name = os.path.join(there, 'S.Z')
    open(name, 'wb').write(story)
    said = os.path.join(there, 'zstack.txt')
    if os.path.exists(said):
        os.remove(said)
    try:
        subprocess.run([exe, '-m', '-w', '80', '-h', '255', 'S.Z'], input=typed.encode('latin1'), capture_output=True, cwd=there,
                       timeout=20, env=dict(os.environ, ZSTACK=said))
    except subprocess.TimeoutExpired:
        pass
    try:
        return path, tuple(map(int, open(said).read().split()))
    except (OSError, ValueError):
        return path, None


def stack(folder, at_once=4, typed=None):
    exe = counting_frotz()
    if not exe:
        raise SystemExit('Frotz is not in banks/games/zork/stories/ext/frotz: python3 tools/test_zork.py fetches it')
    typed = typed or '\n'.join(TYPED) + '\n'
    jobs = [(exe, path, story, typed, n) for n, (path, story) in enumerate(stories_in(folder)) if story[0] in VERSIONS]
    with concurrent.futures.ThreadPoolExecutor(at_once) as pool:
        got = list(pool.map(stack_of, jobs))
    ran = [(d, path) for path, d in got if d]
    print(f'{len(ran):,} stories of {len(jobs):,} ran\n')
    print('| The stack at its deepest, in words | Stories |\n|---|---|')
    below = 0
    for limit in (128, 256, 384, 512, 768, 1024, 1 << 30):
        n = sum(1 for d, _ in ran if d[0] <= limit)
        print(f'| {"to " + str(limit) if limit < 1 << 30 else "more"} | {n - below:,} |')
        below = n
    print('\n| Version | to 128 words | to 256 | to 384 | to 512 | to 768 | Deepest |\n|---|---|---|---|---|---|---|')
    version = {path: story[0] for _, path, story, _, _ in jobs}
    for v in VERSIONS:
        deep = [d[0] for d, path in ran if version[path] == v]
        if not deep:
            continue
        cells, below = [], 0
        for limit in 128, 256, 384, 512, 768:
            n = sum(1 for d in deep if d <= limit)
            cells.append(n - below)
            below = n
        print(f'| {v} | ' + ' | '.join(f'{c:,}' for c in cells) + f' | {max(deep):,} |')
    print('\nthe deepest:')
    for d, path in sorted(ran, reverse=True)[:15]:
        print(f'    {d[0]:>6} words, {d[2]:>4} routines deep, one routine {d[1]:>4}  {os.path.relpath(path, folder)}')
    print('\nthe most words of one routine (its locals, what it pushes, and 2 for the call):')
    for d, path in sorted(ran, key=lambda x: -x[0][1])[:10]:
        print(f'    {d[1]:>6}  {os.path.relpath(path, folder)}')
    return got


def main(args):
    if len(args) >= 2 and args[0] == 'info':
        info(args[1:])
    elif len(args) == 3 and args[0] == 'take':
        take(args[1], args[2])
    elif len(args) == 2 and args[0] == 'count':
        count(args[1])
    elif len(args) in (2, 3) and args[0] == 'stack':
        stack(args[1], int(args[2]) if len(args) == 3 else 4)
    else:
        raise SystemExit(__doc__)


if __name__ == '__main__':
    main(sys.argv[1:])
