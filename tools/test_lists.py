#!/usr/bin/env python3
"""The lists of files: each language shows its own kind only, beside each other, and the file manager shows all.

    python3 tools/test_lists.py

One card has files of every kind, more than a screen of them, one that was deleted, and names that nearly fit. Each ROM is asked for its
list, on the model. What it shows has to be the names of that kind, all of them and in the card's order, on lines that a screen of
80 (for the Apple 1, of 40) characters can hold."""
import os
import sys
import tempfile

import card as cardfile
import harness_forth
import harness_lisp
import harness_prolog
import test_card
import test_files

NAMES = []
for i in range(70):
    NAMES.append(f'GAME{i:02}.B8S')
    if i < 30: NAMES.append(f'PROG{i:02}.BAS')
    if i < 12: NAMES.append(f'L{i}.LSP')
    if i < 22: NAMES.append(f'FACTS{i:03}.PL')
    if i < 9: NAMES += [f'WORDS{i}.FTH', f'O{i}.FS', f'Q{i}.4TH']
    if i < 4: NAMES.append(f'SAVED{i}')
    if i < 7: NAMES.append(f'M{i}.A1')
NAMES += ['X.B8', 'X.BA', 'X.LS', 'X.P', 'X.B9S', 'BAS', 'B8S', 'TWELVE12.B8S', 'TWELVE12.BAS', 'TWELVE12.LSP', 'TWELVE123.PL', 'TWELVE12.FTH', 'LONG.TXT']
GONE = 'GAME05.B8S'                         # it is deleted: its place is empty, and the rest of its name is still there


def image():
    c = cardfile.Card()
    c.format()
    for i, name in enumerate(NAMES):
        c.write(name.encode(), b'10 REM\r\n' * (i % 300))
    c.delete(GONE.encode())
    return c.image()


def look(what, shown, names, wide=80, across=5):
    """shown: the lines of the list"""
    lines = [line for line in shown if line.strip()]
    got = [word for line in lines for word in line.split()]
    problems = []
    if got != names: problems.append(f'it shows {got[:8]} ..., {len(got)} names, and there are {len(names)}')
    if any(len(line) >= wide for line in lines): problems.append('a line is too long')
    if len(lines) != (len(names) + across - 1) // across: problems.append(f'{len(lines)} lines')
    print(f'{what:14}{len(names):4} names on {len(lines):2} lines: ' + ('good' if not problems else 'WRONG: ' + '; '.join(problems)))
    return len(problems)


def kind(*ends):
    return [n for n in NAMES if n != GONE and n.endswith(ends)]


def main():
    bad, made = 0, image()
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, 'card.img')
        open(path, 'wb').write(made)
        out = test_card.Run('b8script', b'\x04', made).out.decode()
        bad += look('B8Script', out.replace('>', '').split('\r\n'), kind('.B8S'))
        for rom in ('basic', 'fbasic'):
            out = test_card.Run(rom, b'FILES\r', made).out.decode()
            bad += look(rom, out[out.index('FILES') + 5:out.rindex('OK')].split('\r\n'), kind('.BAS'))
        out = harness_lisp.run(b'(files)\r', card=path).decode('latin-1')
        bad += look('Lisp', out[out.index('(files)') + 7:out.rindex('nil')].split('\r\n'), kind('.LSP'))
        out = harness_prolog.run(b'files.\r', card=path).decode('latin-1')
        bad += look('Prolog', out[out.rindex('files.') + 6:out.rindex('true')].replace('\r', '').split('\n'), kind('.PL'), across=4)
        out = harness_forth.run(b'DIR\r', card=path).decode('latin-1').replace('\r', '')
        lines = out[out.rindex('DIR') + 3:out.rindex(' ok')].split('\n')
        cells = [line[i:i + 25].split() for line in lines for i in range(0, len(line), 25) if line[i:i + 25].strip()]
        ours = [n for n in NAMES if '.' not in n or n.split('.')[1][0] in 'F4']
        bad += cells != [[n, str(8 * (NAMES.index(n) % 300))] for n in ours]
        print(f'{"Forth":14}{len(ours):4} names with their lengths: ' + ('good' if cells == [[n, str(8 * (NAMES.index(n) % 300))] for n in ours] else f'WRONG: {cells[:6]}'))
        m = test_files.Machine(raw=made)
        everything = [n for n in NAMES if n != GONE]
        for asked, names in (('l', everything), ('l b8s', kind('.B8S')), ('l .txt', ['LONG.TXT']), ('l nil', [])):
            m.type(asked)
            text, pauses = m.until(b'\n'), 0
            while True:
                more = b''
                while not (more.endswith(b'-- more, or Esc --') or more.endswith(b'\r\n> ')):
                    more += os.read(m.p.stdout.fileno(), 65536)
                text += more
                if more.endswith(b'> '):
                    break
                pauses += 1
                m.p.stdin.write(b' ')
            text = text.decode().split('\n', 1)[1].replace('-- more, or Esc --', '').replace('\r                  \r', '')[:-4]
            lines = [line for line in text.split('\r\n') if line.strip()]
            cells = [line[i:i + 26].split() for line in lines for i in range(0, len(line), 26) if line[i:i + 26].strip()]
            want = [[n, str(8 * (NAMES.index(n) % 300))] for n in names]
            good = cells == want and all(len(line) < 80 for line in lines) and pauses == len(lines) // 22
            print(f'{"Files, " + asked:14}{len(names):4} names with their lengths, {pauses} pauses: ' + ('good' if good else f'WRONG: {cells[:5]} {len(cells)}'))
            bad += not good
        m.p.stdin.close()
        m.p.wait()
    sys.exit(bad != 0)


if __name__ == '__main__':
    main()
