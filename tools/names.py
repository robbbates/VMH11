#!/usr/bin/env python3
"""Can Windows take every file name in the repository? If not, a clone there stops with "invalid path", and nothing is checked out.

    python3 tools/names.py

Windows keeps the names of DOS's devices for itself, with any ending: PRN, CON, AUX, NUL, COM1, LPT1 ... It also takes two names that
differ only in capitals for one, and has characters of its own that no name may have. tools/build_roms.sh runs this at its end."""
import collections
import os
import re
import subprocess
import sys

DEVICE = re.compile(r'(con|prn|aux|nul|com\d|lpt\d)(\..*)?', re.I)
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def wrong(paths):
    out, seen = [], collections.defaultdict(set)
    for path in paths:
        parts = path.split('/')
        if any(DEVICE.fullmatch(p) or p.endswith(('.', ' ')) or re.search(r'[<>:"\\|?*]', p) for p in parts):
            out.append(path)
        for i in range(1, len(parts) + 1):
            seen['/'.join(parts[:i]).lower()].add('/'.join(parts[:i]))
    return out + [' and '.join(sorted(same)) for same in seen.values() if len(same) > 1]


if __name__ == '__main__':
    assert wrong(['a/prn.z80', 'a/Con', 'x:y', 'a/B', 'a/b', 'print.z80', 'com.c']) == ['a/prn.z80', 'a/Con', 'x:y', 'a/B and a/b']
    files = subprocess.run(['git', 'ls-files', '-z', '--cached', '--others', '--exclude-standard'], cwd=ROOT, capture_output=True, text=True, check=True).stdout.split('\0')[:-1]
    bad = wrong(files)
    if bad:
        sys.exit('Windows cannot take these names, and nobody could clone the repository there: ' + ', '.join(bad))
    print(f'{len(files)} file names, and Windows takes them all')
