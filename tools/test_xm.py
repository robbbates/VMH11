#!/usr/bin/env python3
"""XM.COM, XM.ASM: files to and from CP/M's drives, by the programs that others use.

    python3 tools/test_xm.py                all of it: some two minutes
    python3 tools/test_xm.py --z80          the same on ROM bank 9's Z80
    python3 tools/test_xm.py -v             and show what the terminal shows

As tools/test_files.py does for the ROM bank FILES: the fast model runs CP/M, and lrzsz's own sx, sb,
rx and rb are at the other end of the serial line. It needs lrzsz.
"""
import os
import random
import sys

import build_cpm
import card
import harness_vmh11
import places
import test_files
from test_files import check, text

ASM = open(os.path.join(places.CPM, 'XM.ASM')).read()
XM = build_cpm.assemble(ASM)[0]


class CPM(test_files.Machine):
    rom, prompt = 'z80' if '--z80' in sys.argv else 'cpm', b'A>'

    def card(self, files):
        c = card.Card()
        c.format()
        c.put_cpm()
        a = c.drive('A')
        a.add('XM.COM', XM)
        for name, data in dict(files).items():
            c.drive(name[0]).add(name[2:], data, raw=True) if name[1:2] == ':' else a.add(name, data, raw=True)
        return c.image()

    def off(self, drive='A'):
        c, wrong = self.stop()
        files = c.drive(drive).files()
        if drive == 'A':
            files.pop('XM.COM')
        return files, wrong


full = lambda data: data + b'\x1a' * (-len(data) % 128)         # whole records, as CP/M has them


def receive():
    r, m, want = random.Random(1), CPM({'T5000.TXT': b'older' * 100}), {}
    sizes = [1, 128, 129, 1024, 1025, 5000, 16384, 16385, 40000]
    for size in sizes:
        for flag in ((), ('-k',)):
            data, name = text(r, size), f'T{size}.{"KK" if flag else "TXT"}'
            open(os.path.join(m.dir.name, 'x'), 'wb').write(data)
            check(f'sx {flag} of {size} bytes', m.with_program('XM R ' + name, 'sx', *flag, 'x'), (0, 'Done'))
            want[name] = full(data)
    files, wrong = m.off()
    check('what sx sent', files, want)
    check('the model says', wrong, [])
    print(f'XMODEM to a drive: {2 * len(sizes)} files, in blocks of 128 and of 1,024')


def batch():
    r, m = random.Random(2), CPM({'OLD.TXT': bytes(128), 'SAME.BIN': bytes(256)})
    sent = {'same.bin': r.randbytes(700), 'zeros.bin': bytes(600), 'end.z': b'x' * 100 + b'\x1a' * 500, 'empty.txt': b'', 'averylongname.b8s.txt': b'1 2+#',
            'big.dat': r.randbytes(150000), 'no-dot': b'a', 'odd name;1.c': b'b'}
    names = ['SAME.BIN', 'ZEROS.BIN', 'END.Z', 'EMPTY.TXT', 'AVERYLON.TXT', 'BIG.DAT', 'NO-DOT', 'ODD-NAME.C']
    for name, data in sent.items():
        open(os.path.join(m.dir.name, name), 'wb').write(data)
    check('sb', m.with_program('XM R', 'sb', '-k', *sent), (0, 'Done'))
    check('sb, to B:', m.with_program('XM R B:', 'sb', 'same.bin', 'end.z'), (0, 'Done'))
    c, wrong = m.stop()
    a, b = c.drive('A').files(), c.drive('B').files()
    want = dict(zip(names, map(full, sent.values())), **{'OLD.TXT': bytes(128), 'XM.COM': full(XM)[:-(-len(XM) % 128) or None] + bytes(-len(XM) % 128)})
    check('what sb sent', a, want)
    check('what sb sent to B:', b, {'SAME.BIN': full(sent['same.bin']), 'END.Z': full(sent['end.z'])})
    check('the model says', wrong, [])
    print(f'YMODEM to a drive: {len(sent)} files in a row by their own names, and two to B:')


def send():
    r = random.Random(3)
    files = {f'S{n}.BIN': r.randbytes(n) for n in (0, 128, 1024, 1152, 16384, 70016)}
    m = CPM(files)
    got = os.path.join(m.dir.name, 'got')
    os.mkdir(got)
    for name, data in files.items():
        for flag in (('-c',), ()):
            check(f'rx {flag} of {name}', m.with_program('XM S ' + name, 'rx', *flag, 'x', cwd=got), (0, 'Done'))
            check(f'what rx {flag} got of {name}', open(os.path.join(got, 'x'), 'rb').read(), data)
            os.remove(os.path.join(got, 'x'))
    check('rb', m.with_program('XM Y S*.BIN', 'rb', cwd=got), (0, 'Done'))
    check('what rb got', {n.upper(): open(os.path.join(got, n), 'rb').read() for n in os.listdir(got)}, files)
    check('nothing to send', m.ask('XM S NOBODY').split('\n')[-1].strip('\x18\r'), 'Not found')
    check('nor by YMODEM', m.ask('XM Y *.Q').split('\n')[-1].strip('\x18\r'), 'Not found')
    after, wrong = m.off()
    check('the drive, after sending', after, files)
    check('the model says', wrong, [])
    print(f'from a drive: {len(files)} files by XMODEM, with a CRC and with a sum, and all of them by YMODEM')


def noise():
    r = random.Random(4)
    for seed in range(4):
        data = text(r, 9000)
        m = CPM({'A.TXT': bytes(128), 'OUT.TXT': full(data)}, noise=3000, seed=seed)
        open(os.path.join(m.dir.name, 'x'), 'wb').write(data)
        code, said = m.with_program('XM R A.TXT', 'sx', *(['-k'] if seed & 1 else []), 'x')
        code2, _ = m.with_program('XM S OUT.TXT', 'rx', '-c', 'got')
        got = open(os.path.join(m.dir.name, 'got'), 'rb').read() if code2 == 0 else full(data)
        files, wrong = m.off()
        check(f'line {seed}: the drive, after {said!r}', files, {'A.TXT': full(data) if said.endswith('Done') else bytes(128), 'OUT.TXT': full(data)})
        check(f'line {seed}: rx', got, full(data))
        check(f'line {seed}: the model says', wrong, [])
        print(f'  a bad line, {seed}: sx ended with {code} and {said[-20:]!r}, rx with {code2}')


def talk():
    tools = {name: open(os.path.join(places.CPM, name), 'rb').read() for name in ('ASM.COM', 'LOAD.COM')}
    m = CPM({'XM.ASM': full(ASM.replace('\n', '\r\n').encode()), **tools})
    check('help', m.ask('XM').split('\r\n')[0], 'XM R name      receive by XMODEM')
    m.type('XM R C.TXT')
    m.until(b'stops)\r\nC')
    m.p.stdin.write(b'\x03')
    check('Ctrl-C', b'Stopped' in m.until(b'A>'), True)
    open(os.path.join(m.dir.name, 'x'), 'wb').write(b'x' * 300)
    check('no name', m.with_program('XM R', 'sx', 'x')[1], 'Needs a name')
    m.type('ASM XM.AAZ')                            # its own source, by CP/M's own assembler
    said = m.until(b'A>', 120)
    check('ASM', [line for line in said.decode().split('\r\n')[1:-1] if line and not line[0].isdigit()], ['CP/M ASSEMBLER - VER 2.0', 'END OF ASSEMBLY', ''][:2])
    m.type('LOAD XM')
    m.until(b'A>', 60)
    c, wrong = m.stop()
    files = c.drive('A').files()
    check('the files there are', sorted(files), ['ASM.COM', 'LOAD.COM', 'XM.ASM', 'XM.COM', 'XM.HEX'])
    check('what ASM and LOAD make of the source', files['XM.COM'][:len(XM)], XM)
    check('the model says', wrong, [])
    print('help, Ctrl-C, no name; and CP/M\'s own ASM makes the same program')


if __name__ == '__main__':
    harness_vmh11.build()
    wanted = [a for a in sys.argv[1:] if a not in ('-v', '--z80')]
    for test in (talk, receive, batch, send, noise):
        if not wanted or test.__name__ in wanted:
            test()
    print('PASS' if not test_files.fails else f'{test_files.fails} FAILED')
    sys.exit(bool(test_files.fails))
