#!/usr/bin/env python3
"""Make the public repository, VMH11, out of this private one, VMH11dev.

    python3 tools/publish.py ../VMH11           the folder of a clone of robbbates/VMH11: it becomes the same as what is committed here
    git -C ../VMH11 diff --cached --stat        look, and then
    git -C ../VMH11 commit -m "..." && git -C ../VMH11 push

Only what is committed goes over, and nothing of the history. Left out is what is only for working on it: PRIVATE. A link to one of those
becomes plain words. Two files are added, for GitHub Pages: .nojekyll, so that every file is served as it is, and index.html, which leads to
the simulator. The history here has software in it whose owners never said that it may be passed on: so this repository itself stays private."""
import fnmatch
import io
import os
import re
import subprocess
import sys
import tarfile

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
PRIVATE = ['CLAUDE.md', 'notes/stage-*.md', 'notes/hardware-session.md']
FRONT = '''<!doctype html>
<meta charset="utf-8"><title>VMH11</title>
<meta http-equiv="refresh" content="0; url=simulator/index.html">
<p><a href="simulator/index.html">VMH11 in your browser</a></p>
'''


def private(path):
    return any(fnmatch.fnmatch(path, p) for p in PRIVATE)


def plain(text, path):
    """Links to what stays here become plain words"""
    def one(m):
        to = os.path.normpath(os.path.join(os.path.dirname(path), m[2].split('#')[0]))
        return m[1].strip('`') if private(to) else m[0]
    return re.sub(r'\[([^\]\n]+)\]\(([^)\s]+)\)', one, text)


def main():
    to = sys.argv[1]
    git = lambda *a, where=ROOT: subprocess.run(['git', '-C', where, *a], check=True, capture_output=True).stdout
    assert os.path.exists(os.path.join(to, '.git')), f'{to} is no clone'
    assert b'VMH11dev' not in git('remote', '-v', where=to), 'that is a clone of the private one'
    want = [p for p in git('ls-files', '-z').decode().split('\0') if p and not private(p)]
    old = [p for p in git('ls-files', '-z', where=to).decode().split('\0') if p]
    for p in old:
        if p not in want:
            os.remove(os.path.join(to, p))
    kept = tarfile.open(fileobj=io.BytesIO(git('archive', 'HEAD')))
    for p in want:
        member = kept.getmember(p)
        data = kept.extractfile(member).read()
        if p.endswith('.md'):
            data = plain(data.decode(), p).encode()
        os.makedirs(os.path.dirname(os.path.join(to, p)) or to, exist_ok=True)
        open(os.path.join(to, p), 'wb').write(data)
        os.chmod(os.path.join(to, p), 0o755 if member.mode & 0o100 else 0o644)
    open(os.path.join(to, '.nojekyll'), 'w').close()
    open(os.path.join(to, 'index.html'), 'w').write(FRONT)
    git('add', '-A', where=to)
    print(f'{len(want)} files. ', git('diff', '--cached', '--shortstat', where=to).decode().strip() or 'Nothing is new')


if __name__ == '__main__':
    main()
