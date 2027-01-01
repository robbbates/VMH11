#!/usr/bin/env python3
"""Record what real programs on Linux say to a VT100, for tools/test_term.py: it says the same to the terminal's ROM.

    python3 tools/record_term.py            records all of them again, into tools/sessions/

Each program runs in a window of 24 rows by 80 that exists only here. Keys are typed for it, and what it sends is kept, byte for byte. So this needs Linux, vi (vim), less, and
top, and nobody at the keyboard.
"""
import concurrent.futures
import fcntl
import os
import pty
import select
import signal
import struct
import sys
import tempfile
import termios
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEXT = ''.join(f'Line {n}: ' + ['a short one', 'one with a tab\there', 'größer, naïve, “quoted” – and a box ┌─┐',
               'one that is a good deal longer than the window is wide, so that an editor has to break it somewhere, and has to count it as two',
               'int main(void) { return 0; }', ''][n % 6] + '\n' for n in range(1, 121))


def record(command, keys, term='vt100', answer=None, quiet=0.25, most=20):
    """What the command says while the keys are typed, one after the other, each when it has become quiet. answer(data): what a terminal would send back."""
    pid, fd = pty.fork()
    if not pid:
        env = {'PATH': os.environ['PATH'], 'HOME': tempfile.gettempdir(), 'TERM': term, 'LANG': 'C.UTF-8', 'LC_ALL': 'C.UTF-8'}
        fcntl.ioctl(0, termios.TIOCSWINSZ, struct.pack('HHHH', 24, 80, 0, 0))
        os.execvpe(command[0], command, env)
    said, keys, start = b'', list(keys), time.time()
    while time.time() - start < most:
        if select.select([fd], [], [], quiet)[0]:
            try:
                data = os.read(fd, 65536)
            except OSError:                                 # it has ended
                break
            said += data
            if answer and (back := answer(data)):
                os.write(fd, back)
        elif keys:
            os.write(fd, keys.pop(0).encode())
        else:
            break
    try:
        os.kill(pid, signal.SIGKILL)
    except ProcessLookupError:
        pass
    os.waitpid(pid, 0)
    os.close(fd)
    return said


def main():
    folder = os.path.join(ROOT, 'tools', 'sessions')
    os.makedirs(folder, exist_ok=True)
    with tempfile.TemporaryDirectory() as d:
        name = os.path.join(d, 'words.txt')
        with open(name, 'w') as f:
            f.write(TEXT)
        vi = ['\x06', '\x06', '\x02', 'jjjj', 'dd', 'p', 'u', '10G', 'iA new line.\r\x1b', 'x', 'x', 'O\tand one above\x1b', 'J', '\x05', '\x05', '\x19', '/short\r', 'n', 'G', 'gg', 'yy5p', '3dd', 'ofour words more\x1b',
              ':split\r', '\x06', ':q\r', ':set number\r', '\x04', ':q!\r']
        with concurrent.futures.ProcessPoolExecutor() as four:
            said = {'vi.bin': four.submit(record, ['vi', '-u', 'NONE', '-N', '-i', 'NONE', '-n', name], vi),
                    'vi-color.bin': four.submit(record, ['vi', '-u', 'NONE', '-N', '-i', 'NONE', '-n', '-c', 'syntax on', '-c', 'set hlsearch', name], vi, 'xterm-256color'),
                    'less.bin': four.submit(record, ['less', name], [' ', ' ', 'b', 'j', 'j', 'k', 'k', '/longer\r', 'n', 'G', 'g', 'q']),
                    'top.bin': four.submit(record, ['top', '-d', '1', '-p', str(os.getpid())], ['1', 'z', 'x', 'h', ' ', 'q'], quiet=1.2)}
            said = {name: one.result() for name, one in said.items()}
    for name, data in said.items():
        with open(os.path.join(folder, name), 'wb') as f:
            f.write(data)
        print(f'{name}: {len(data)} bytes')


if __name__ == '__main__':
    sys.exit(main())
