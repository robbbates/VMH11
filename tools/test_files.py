#!/usr/bin/env python3
"""FILES, files.asm: files over the serial line, by the programs that others use.

    python3 tools/test_files.py             all of it: a minute and a half
    python3 tools/test_files.py -v          and show what the terminal shows

The fast model runs the ROM with a card in it (model serve), and lrzsz's own sx, sb and rx talk to
it: a real XMODEM and a real YMODEM, written by other people. So this needs lrzsz (on Debian and
Ubuntu: apt install lrzsz). Some runs have a bad line: now and then a byte is changed on the way,
or left out. Afterwards the card's image is taken apart by tools/card.py.
"""
import os
import random
import select
import subprocess
import sys
import tempfile
import time

import card
import harness_vmh11
import places

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..')
SPEED = 8                           # times as fast as the real machine
verbose = '-v' in sys.argv
fails = 0


class Machine:
    """The ROM in the model, with a card. noise: one byte in so many goes wrong on the way, in both directions."""

    rom, prompt = 'files', b'> '

    def card(self, files):
        c = card.Card()
        c.format()
        for name, data in dict(files).items():
            c.write(name.encode(), data)
        return c

    def __init__(self, files=(), noise=0, seed=1, raw=None, opts=''):
        self.dir = tempfile.TemporaryDirectory()
        self.path = os.path.join(self.dir.name, 'card.img')
        (self.card(files) if raw is None else raw if isinstance(raw, card.Card) else card.Card(raw)).save(self.path)
        self.noise, self.random, self.shown = noise, random.Random(seed), b''
        self.err = open(os.path.join(self.dir.name, 'err'), 'w+')
        env = dict(os.environ, MODEL_CARD=self.path, MODEL_CARD_OUT=self.path, MODEL_CARD_OPTS=opts, **harness_vmh11.watched(self.rom))
        self.p = subprocess.Popen([harness_vmh11.MODEL, 'serve', places.rom(self.rom + '.bin'), str(SPEED)],
                                  stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=self.err, bufsize=0, env=env)
        self.until(self.prompt)

    def until(self, what, seconds=30):
        """Read what the machine sends until this has come."""
        got, end = b'', time.time() + seconds
        while what not in got:
            if time.time() > end or not select.select([self.p.stdout], [], [], max(0, end - time.time()))[0]:
                raise RuntimeError(f'{what!r} did not come. What did: {got[-300:]!r}')
            got += os.read(self.p.stdout.fileno(), 65536)
        self.shown += got
        if verbose:
            print(got.decode('latin-1').replace('\r', ''), end='')
        return got

    def type(self, line):
        self.p.stdin.write(line.encode('latin-1') + b'\r')

    def ask(self, line):
        """Type a line. What it prints, up to the next prompt."""
        self.type(line)
        return self.bare(self.until(self.prompt).split(b'\n', 1)[1]).decode('latin-1').strip()

    def bare(self, said):
        """Without the prompt. This ROM's starts with the name of a folder."""
        said = said[:-len(self.prompt)]
        if self.rom == 'files':
            said, _, self.here = said.rpartition(b'\r\n')
        return said

    def spoil(self, data):
        if not self.noise:
            return data
        out = bytearray()
        for b in data:
            x = self.random.random() * self.noise
            if x < 0.7:
                out.append(b ^ 1 << self.random.randrange(8))
            elif x >= 1:
                out.append(b)
        return bytes(out)

    def with_program(self, line, *program, cwd=None):
        """Type a line, and when the ROM says to start, run a program at the other end of the serial line."""
        self.type(line)
        self.until(b'stops)\r\n')
        q = subprocess.Popen(program, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, bufsize=0, cwd=cwd or self.dir.name)
        end = time.time() + 120
        while q.poll() is None:
            if time.time() > end:
                q.kill()
                raise RuntimeError(f'{program[0]} never ended')
            for f in select.select([self.p.stdout, q.stdout], [], [], 0.05)[0]:
                data = os.read(f.fileno(), 65536)
                try:
                    (q.stdin if f is self.p.stdout else self.p.stdin).write(self.spoil(data))
                except BrokenPipeError:
                    pass
        rest = q.stdout.read()
        if rest:
            self.p.stdin.write(self.spoil(rest))
        said = self.bare(self.until(self.prompt)).replace(b'C', b'').strip(b'\r\n \x06\x15\x18')
        return q.returncode, said.decode('latin-1')

    def stop(self):
        """Switch it off. The card, and what the model found wrong."""
        self.p.stdin.close()
        self.p.wait()
        self.err.seek(0)
        return card.Card.load(self.path), [line.strip() for line in self.err if not line.startswith('steps:')]

    def off(self):
        """The same, but the card's files, and with a look at the 0 that follows each."""
        c, wrong = self.stop()
        files = {}
        for n, name, length in c.files():
            where = (card.FOLDERS[c.find(name)[0]] << 16) + 256 * n
            files[name.decode('latin-1')] = c.get(where, 256)[:length]
            if length < 131072 and c.get(where, 256)[length]:
                wrong.append(f'{name}: no 0 after its last byte')
        return files, wrong


def check(what, got, want):
    global fails
    if got != want:
        fails += 1
        show = lambda x: {n: len(d) for n, d in x.items()} if isinstance(x, dict) else x
        print(f'  FAIL {what}: {show(got)!r}, not {show(want)!r}')


def text(r, n):
    return bytes(r.choice(b'abcdefgh ijkl\r\n0123456789') for _ in range(max(0, n - 1))) + b'!' * (n > 0)


def receive():
    r, n = random.Random(1), 0
    sizes = [1, 127, 128, 129, 511, 512, 513, 1023, 1024, 1025, 4096, 5000, 20000]
    m, want = Machine(), {}
    for size in sizes:
        for flag in ((), ('-k',)):
            data, name = text(r, size), f'T{size}{"K" if flag else ""}.TXT'
            open(os.path.join(m.dir.name, 'x'), 'wb').write(data)
            check(f'sx {flag} of {size} bytes', m.with_program('r ' + name.lower(), 'sx', *flag, 'x'), (0, 'Done'))
            want[name] = data
            n += 1
    files, wrong = m.off()
    check('what sx sent', files, want)
    check('the model says', wrong, [])
    print(f'XMODEM to the card: {n} files, in blocks of 128 and of 1,024')


def batch():
    r, m = random.Random(2), Machine({'OLD.TXT': b'as it was', 'SAME.BIN': b'older'})
    sent = {'same.bin': r.randbytes(700), 'Zeros.bin': bytes(600), 'endz.bin': b'x' * 100 + b'\x1a' * 500, 'empty.txt': b'', 'averylongname.b8s': b'1 2+#', 'big.z3': r.randbytes(131072 - 512)}
    for name, data in sent.items():
        open(os.path.join(m.dir.name, name), 'wb').write(data)
    check('sb', m.with_program('r', 'sb', '-k', *sent), (0, 'Done'))
    check('one more, with a name that was typed', m.with_program('r other.bin', 'sb', 'same.bin'), (0, 'Done'))
    listed = [line[i:i + 26].rstrip() for line in m.ask('l').split('\r\n') for i in range(0, len(line), 26)]           # three on a line
    listed += [line[:26].rstrip() for line in (m.ask('f z'), m.ask('l'))[1].split('\r\n')]                            # (a story has a folder of its own)
    want = {name.upper()[:12]: data for name, data in sent.items()}
    want.update({'OLD.TXT': b'as it was', 'OTHER.BIN': sent['same.bin']})
    check('L', sorted(listed), sorted(f'{name:14}{len(data)}' for name, data in want.items()))
    files, wrong = m.off()
    check('what sb sent', files, want)
    check('the model says', wrong, [])
    print(f'YMODEM to the card: {len(sent)} files in a row, by their own names and to the byte')


def send():
    r, files = random.Random(3), {}
    for size in (0, 1, 127, 128, 129, 512, 513, 5000, 70000):
        files[f'S{size}.BIN'] = r.randbytes(size)
    m = Machine(files)
    for name, data in files.items():
        for flag in (('-c',), ()):
            got = os.path.join(m.dir.name, 'got')
            check(f'rx {flag} of {name}', m.with_program('s ' + name, 'rx', *flag, 'got'), (0, 'Done'))
            check(f'what rx {flag} got of {name}', open(got, 'rb').read(), data + b'\x1a' * (-len(data) % 128))
            os.remove(got)
    after, wrong = m.off()
    check('the card, after sending', after, files)
    check('the model says', wrong, [])
    print(f'XMODEM from the card: {len(files)} files, with a CRC and with a sum')


def noise():
    r = random.Random(4)
    for seed in range(6):
        data = text(r, 9000)
        m = Machine({'A.TXT': b'as it was', 'OUT.TXT': data}, noise=3000, seed=seed)
        open(os.path.join(m.dir.name, 'x'), 'wb').write(data)
        code, said = m.with_program('r a.txt', 'sx', *(['-k'] if seed & 1 else []), 'x')
        code2, _ = m.with_program('s out.txt', 'rx', '-c', 'got')
        got = open(os.path.join(m.dir.name, 'got'), 'rb').read() if code2 == 0 else data
        files, wrong = m.off()
        check(f'line {seed}: the card, after {said!r}', files, {'A.TXT': data if said.endswith('Done') else b'as it was', 'OUT.TXT': data})
        check(f'line {seed}: rx', got.rstrip(b'\x1a'), data)
        check(f'line {seed}: the model says', wrong, [])
        print(f'  a bad line, {seed}: sx ended with {code} and {said[-20:]!r}, rx with {code2}')


def folders():
    """F goes to a folder. A name's ending can say another one, whatever that is: for R, S and D, and for each file that YMODEM brings."""
    m = Machine()
    check('F', m.ask('f'), 'TXT B8S BAS LSP FTH PL Z CH8 PTP A1 P ST')
    check('no such folder', (m.ask('f nil'), m.here), ('Not found', b'TXT'))
    sent = {name: name.encode() * 40 for name in ('a.b8s', 'b.bas', 'c.lsp', 'd.fth', 'e.fs', 'f.4th', 'g.fb', 'h.pl', 'i.z5', 'j.z8b', 'k.sav', 'l.ch8', 'm.ptp', 'n.a1', 'r.p', 'zx81.rom', 's.st', 't.im', 'o.txt', 'p.bin', 'q')}
    for name, data in sent.items():
        open(os.path.join(m.dir.name, name), 'wb').write(data)
    check('F PL', (m.ask('f pl'), m.here), ('', b'PL'))
    check('sb', m.with_program('r', 'sb', *sent), (0, 'Done'))
    check('it is still in PL', m.here, b'PL')
    check('one by XMODEM', m.with_program('r x.bas', 'sx', 'b.bas'), (0, 'Done'))
    check('one with no ending', m.with_program('r y', 'sx', 'q'), (0, 'Done'))
    check('D', m.ask('d l.ch8'), 'Done')
    check('S', m.with_program('s n.a1', 'rx', '-c', 'got'), (0, 'Done'))
    check('what rx got', open(os.path.join(m.dir.name, 'got'), 'rb').read().rstrip(b'\x1a'), sent['n.a1'])
    c, wrong = m.stop()
    want = {name.upper(): 'PL' if name in ('o.txt', 'p.bin', 'q') else card.folder_of(name) for name in sent if name != 'l.ch8'}
    want.update({'X.BAS': 'BAS', 'Y': 'PL'})
    got = {name.decode(): folder for folder in card.FOLDERS for _, name, _ in c.files(folder)}
    check('where they are', got, want)
    check('and whole', {n: c.read(n.encode()) for n in got if n not in ('X.BAS', 'Y')}, {n.upper(): d for n, d in sent.items() if n != 'l.ch8'})
    check('the model says', wrong, [])
    print(f'folders: {len(sent)} files in a row find their own')


def talk():
    m = Machine({'A.TXT': b'a', 'B.TXT': b'b'})
    help_ = 'F [BAS] folder  L list  R [name] receive  S name send  D name delete'
    for line, want in (('x', help_), ('d a.txt', 'Done'), ('d a.txt', 'Not found'), ('s nobody', 'Not found'), ('s', 'Needs a name'), ('d', 'Needs a name'), ('L', f'{"B.TXT":14}1'), ('zz\x08\x08\x7fl', f'{"B.TXT":14}1')):
        got = m.ask(line)
        check(line, got.split('\r\n')[-1] if '\x08' not in line else got.split('\n')[-1], want)
    m.type('r c.txt')
    m.until(b'C')
    m.p.stdin.write(b'\x03')
    check('Ctrl-C', b'Stopped' in m.until(b'> '), True)
    open(os.path.join(m.dir.name, 'x'), 'wb').write(b'x' * 300)
    check('no name', m.with_program('r', 'sx', 'x')[1], 'Needs a name')
    files, wrong = m.off()
    check('the card', files, {'B.TXT': b'b'})
    check('the model says', wrong, [])
    m = Machine({f'F{i}': b'x' for i in range(255)})
    check('a full card', m.ask('r new').split('\r\n')[-1], 'Card full')
    m.off()
    m = Machine(raw=b'\xEB' * 8192)
    check('a card that is not ours', m.ask('l'), 'Not formatted')
    m.p.stdin.close()
    m.p.wait()
    check('it was not written to', set(card.Card.load(m.path).get(0, 16)), {0xEB})
    m = Machine(opts='out=1')
    check('no card', m.ask('l'), 'No card')
    m.off()
    print('the commands, and what can be wrong with them')


if __name__ == '__main__':
    harness_vmh11.build()
    talk()
    folders()
    receive()
    batch()
    send()
    noise()
    print('PASS' if not fails else f'{fails} FAILED')
    sys.exit(bool(fails))
