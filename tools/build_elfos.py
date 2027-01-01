#!/usr/bin/env python3
"""Make the disk of Elf/OS that is in this repository, from Mike Riley's sources.

    python3 tools/build_elfos.py --clones FOLDER [--work FOLDER]

FOLDER has clones of his repositories beside each other, from https://github.com/rileym65: each has the name that it has there. KERNEL and TOOLS
below say which, and at which commit. Three of them are only used here and are not passed on, for nothing in them says who may: Link-02 and RcAsm,
with which his programs are put together, and no more than that. (Asm-02 has his words.) They are compiled here with cc.

Out come banks/computers/elf/software/elfos.disk.gz and a line for each file that is on it. banks/computers/elf/software/README.md has his words.
"""
import argparse
import os
import re
import shutil
import struct
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import elfos                                            # noqa: E402
import places                                           # noqa: E402

MEGABYTES = 8
# a file on the disk: (the repository, its source, how it is assembled)
TOOLS = {
    '/bin/dir': ('Elf-Elfos-dir', 'dir.asm'), '/bin/chdir': ('Elf-Elfos-chdir', 'chdir.asm'), '/bin/mkdir': ('Elf-Elfos-mkdir', 'mkdir.asm'),
    '/bin/rmdir': ('Elf-Elfos-rmdir', 'rmdir.asm'), '/bin/copy': ('Elf-Elfos-copy', 'copy.asm'), '/bin/del': ('Elf-Elfos-del', 'del.asm'),
    '/bin/rename': ('Elf-Elfos-rename', 'rename.asm'), '/bin/type': ('Elf-Elfos-type', 'type.asm'), '/bin/chmod': ('Elf-Elfos-chmod', 'chmod.asm'),
    '/bin/free': ('Elf-Elfos-free', 'free.asm'), '/bin/stat': ('Elf-Elfos-stat', 'stat.asm'), '/bin/ver': ('Elf-Elfos-ver', 'ver.asm'),
    '/bin/date': ('Elf-Elfos-date', 'date.asm'), '/bin/touch': ('Elf-Elfos-touch', 'touch.asm'), '/bin/hexdump': ('Elf-Elfos-hexdump', 'hexdump.asm'),
    '/bin/dump': ('Elf-Elfos-dump', 'dump.asm'), '/bin/crc': ('Elf-Elfos-crc', 'crc.asm'), '/bin/exec': ('Elf-Elfos-exec', 'exec.asm'),
    '/bin/help': ('Elf-Elfos-help', 'help.asm'), '/bin/patch': ('Elf-Elfos-patch', 'patch.asm'), '/bin/load': ('Elf-Elfos-load', 'load.asm'),
    '/bin/save': ('Elf-Elfos-save', 'save.asm'), '/bin/lbr': ('Elf-Elfos-lbr', 'lbr.asm'), '/bin/sys': ('Elf-Elfos-sys', 'sys.asm'),
    '/bin/minimon': ('Elf-Elfos-minimon', 'minimon.asm'), '/bin/himem': ('Elf-Elfos-himem', 'himem.asm'),
    '/bin/xr': ('Elf-Elfos-xr', 'xr.asm'), '/bin/xs': ('Elf-Elfos-xs', 'xs.asm'), '/bin/kread': ('Elf-Elfos-kread', 'kread.asm'),
    '/bin/edit': ('Elf-Elfos-edit', 'edit.asm'), '/bin/sedit': ('Elf-Elfos-sedit', 'sedit.asm'), '/bin/asm': ('Elf-Elfos-asm', 'asm.asm'),
    '/bin/asm2': ('Elf-Elfos-asm2', 'asm2.asm'), '/bin/link2': ('Elf-Elfos-asm2', 'link2.asm'),
    '/bin/visual02': ('Elf-Elfos-visual02', 'visual02.asm'), '/bin/vtl2': ('Elf-Elfos-VTL2', 'vtl2.asm'), '/bin/mouse': ('Elf-Elfos-Mouse83', 'mouse.asm'),
    '/bin/pilot': ('Elf-Elfos-Pilot', 'pilot.asm'), '/bin/basic': ('Elf-RcBasic', 'rcbasic.asm'), '/bin/forth': ('Elf-RcForth', 'forth.asm'),
    '/bin/lisp': ('Elf-RcLisp', 'rclisp.asm'), '/bin/zrun': ('Elf-zrun3', 'zrun.asm'),
}
NOTICE = '''Elf/OS, and the programs in /bin:

This software is copyright by Michael H Riley
You have permission to use, modify, copy, and distribute
this software so long as this copyright notice is retained.
This software may not be used in commercial applications
without express written permission from the author.

The kernel is 4.1.1 with a small change: it reads and writes files faster.
Sources: github.com/rileym65
'''
MACROS = '''; Shorthand that the sources of Elf/OS 5 use and do not bring along
.op "PUSH","N","8$1 73 9$1 73"
.op "POP","N","60 72 B$1 F0 A$1"
.op "CALL","W","D4 W1"
.op "RTN","","D5"
.op "MOV","NR","8$2 A$1 9$2 B$1"
.op "MOV","NW","F8 L2 A$1 F8 H2 B$1"
.op "OP","W","D9 L1"
.op "OP2","WB","D9 L1 L2"
r7_:      equ     1
r8_:      equ     2
rA_:      equ     4
rB_:      equ     8
rC_:      equ     16
rD_:      equ     32
rF_:      equ     64
'''


def run(*args, cwd):
    try:
        done = subprocess.run(args, cwd=cwd, capture_output=True, timeout=20)
    except subprocess.TimeoutExpired:
        return 1, 'it never ends'
    return done.returncode, done.stdout.decode('latin-1') + done.stderr.decode('latin-1')


def compiled(clones, work, name, parts, out):
    """One of his programs for the PC"""
    folder = os.path.join(work, name)
    if not os.path.exists(os.path.join(folder, out)):
        shutil.copytree(os.path.join(clones, name), folder, dirs_exist_ok=True)
        # His programs move a text a few letters down with strcpy, onto itself. Today's C library may spoil it then: here it is a copy that minds
        open(os.path.join(folder, 'minds.h'), 'w').write('#include <string.h>\n#undef strcpy\n'
             'static char *minds(char *to, const char *from) { return memmove(to, from, strlen(from) + 1); }\n#define strcpy minds\n')
        rc, said = run('cc', '-w', '-O1', '-include', 'minds.h', '-o', out, *parts, cwd=folder)
        if rc:
            raise SystemExit(f'{name} does not compile:\n{said[-2000:]}')
    return os.path.join(folder, out)


def rows(text):
    """Bytes from what his assemblers write: lines of :ADDRESS and bytes"""
    out, at = {}, 0
    for word in text.split():
        if word[0] == ':':
            at = int(word[1:], 16)
        elif re.fullmatch('[0-9A-Fa-f]{2}', word):
            out[at] = int(word, 16)
            at += 1
    return out


def program(made):
    """A program as Elf/OS has it: where it goes, how long it is, where it starts, and its bytes. His older sources have a piece at $8000 too, for a
    ROM that nobody here has"""
    body = {at: b for at, b in made.items() if at < 0x8000}
    low, high = min(body), max(body)
    return struct.pack('>HHH', low, high + 1 - low, low) + bytes(body.get(at, 0) for at in range(low, high + 1))


def ours():
    """Our own programs: as they are typed for Pilot, Mouse and the assembler, and as BASIC, Forth, Lisp and VTL2 save them. tools/test_elf.py --programs makes those"""
    top = os.path.join(places.ELF, 'programs')
    for folder in ('asm', 'mouse', 'pilot'):
        for name in sorted(os.listdir(os.path.join(top, folder))):
            yield f'/{folder}/{name}', open(os.path.join(top, folder, name)).read().replace('\n', '\r\n').encode()
    for name in sorted(os.listdir(os.path.join(top, 'saved'))):
        yield '/' + name.replace('-', '/'), open(os.path.join(top, 'saved', name), 'rb').read()


def main():
    ask = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ask.add_argument('--clones', required=True)
    ask.add_argument('--work', default=os.path.join(places.folder('elf'), 'build', 'elfos'))
    ask.add_argument('--only', help='one of the files, and its assembler\'s words')
    ask.add_argument('--fresh', action='store_true', help='assemble everything again. Else what is there from the last time is taken')
    how = ask.parse_args()
    clones, work = os.path.abspath(how.clones), os.path.abspath(how.work)
    os.makedirs(work, exist_ok=True)
    asm02 = compiled(clones, work, 'Asm-02', ['asm.c'], 'asm02')
    rcasm = compiled(clones, work, 'RcAsm', ['asm.c', 'asmcmds.c', 'mstrings.c', 'support.c'], 'rcasm')
    link02 = compiled(clones, work, 'Link-02', ['main.c'], 'link02')
    bios = open(os.path.join(clones, 'Elf-BIOS', 'bios.inc')).read() + '\nf_nbread:   equ  0ff84h\n'
    kernel_inc = open(os.path.join(clones, 'Elf-Elfos-Kernel', 'kernel.inc')).read()

    def staged(name, path=''):                          # (each in a folder of its own, for four are made at once)
        folder = os.path.join(work, 'made', path.strip('/').replace('/', '-') or 'kernel', name)
        shutil.rmtree(folder, ignore_errors=True)
        shutil.copytree(os.path.join(clones, name), folder, ignore=shutil.ignore_patterns('.git'))
        for file, text in (('bios.inc', bios), ('kernel.inc', kernel_inc), ('macros.inc', MACROS), ('date.inc', '           db      81h,1\n           dw      2027\n'),
                           ('build.inc', '           dw      1\n')):
            for to in (folder, os.path.dirname(folder)):                   # (some ask for it beside them, and some one folder up)
                open(os.path.join(to, file), 'w').write(text)
        return folder

    # the kernel: 4.1.1, for that is what his tools were written for. (Version 5 is newer, but its opendir wants something else from who calls it: with
    # these tools it reads over its own tables.) main.asm comes first and final.asm last, and the order of the rest does not matter
    kept = os.path.join(work, 'kept', 'kernel')
    if not os.path.exists(kept) or how.fresh:
        folder = staged('Elf-Elfos-Kernel')
        shutil.copy(os.path.join(places.ELF, 'runs.asm'), folder)
        for file, where, name in (('read.asm', 'read2:     lda ', 'readrun'), ('write.asm', 'write1:    ldn ', 'writerun')):   # (see runs.asm)
            text = open(os.path.join(folder, file), encoding='latin-1').read()
            assert text.count(where) == 1
            label, op = where[:11], where[11:]
            text = text.replace(where, f'{label}sep     scall\n           dw      {name}\n           {op}').replace('           extrn   settrx', f'           extrn   settrx\n           extrn   {name}', 1)
            open(os.path.join(folder, file), 'w', encoding='latin-1').write(text)
        names = ['main.asm'] + sorted(f for f in os.listdir(folder) if f.endswith('.asm') and f not in ('main.asm', 'final.asm')) + ['final.asm']

        def part(name):
            # Some of them include a file, or say what a name stands for, inside a procedure. Today's assembler would take such a number for a place in the
            # procedure, and the linker would move it along: so these lines go above it
            at, lines = os.path.join(folder, name), open(os.path.join(folder, name), encoding='latin-1').read().split('\n')
            fixed = [x for x in lines if re.match(r'#include|\w+:\s+equ\s(?!.*\$)', x)]
            if name != 'main.asm':
                open(at, 'w', encoding='latin-1').write('\n'.join(fixed + [x for x in lines if x not in fixed]))
            return name, run(asm02, '-l', '-L', name, cwd=folder)[1]
        with ThreadPoolExecutor(4) as pool:
            for name, said in pool.map(part, names):
                if '***ERROR' in said:
                    raise SystemExit(f'the kernel, {name}:\n' + '\n'.join(x for x in said.split('\n') if 'ERROR' in x))
        rc, said = run(link02, *(n[:-4] + '.prg' for n in names), '-s', '-S', 'kernel.sym', '-b', '-o', 'kernel.bin', cwd=folder)
        if re.search(r'(?i)errors *: *[1-9]|unresolved|not found', said):
            print(said[-500:])
        end = int(re.search(r'(?m)^mddta +(\w+)', open(os.path.join(folder, 'kernel.sym')).read()).group(1), 16) + 512
        if end > 0x2000:
            raise SystemExit(f'the kernel with its buffers ends at {end:04X}: it must not pass 2000, where the programs begin')
        print(f'{0x2000 - end:6} bytes free above the kernel')
        os.makedirs(os.path.dirname(kept), exist_ok=True)
        shutil.copy(os.path.join(folder, 'kernel.bin'), kept)
    kernel = open(kept, 'rb').read()
    print(f'{len(kernel):6} the kernel')

    disk = elfos.Disk.new(MEGABYTES * 2048)
    disk.kernel(kernel)
    for d in ('/bin', '/hlp', '/cfg', '/basic', '/forth', '/lisp', '/pilot', '/asm'):
        disk.mkdir(d)
    # his words ask for it: the notice goes with every copy
    disk.write('/notice.txt', NOTICE.replace('\n', '\r\n').encode())
    bad = []
    wanted = {p: w for p, w in TOOLS.items() if how.only in (None, p)}

    def make(item):
        path, (repo, source) = item
        kept = os.path.join(work, 'kept', path.strip('/').replace('/', '-'))
        if os.path.exists(kept) and not how.only and not how.fresh:
            return path, open(kept, 'rb').read(), ''
        folder = staged(repo, path)
        makefile = open(os.path.join(folder, 'Makefile'), encoding='latin-1').read()
        text = open(os.path.join(folder, source), encoding='latin-1').read()
        stem = source[:-4]
        if 'rcasm' in makefile and 'asm02' not in makefile:
            shutil.copy(os.path.join(clones, 'RcAsm', '1802.def'), folder)
            if re.search(r'(?i)\bhimem\b', text) and not re.search(r'(?m)^himem:', text + kernel_inc):
                open(os.path.join(folder, 'kernel.inc'), 'a').write('\nhimem:      equ    0442h\n')      # (an older version of that file had it)
            if source in ('vtl2.asm', 'mouse.asm'):     # (in these two, ret is the way back from a call, and not the 1802's own RET: an older 1802.def had it so)
                open(os.path.join(folder, source), 'w', encoding='latin-1').write(re.sub(r'(?m)^(\w*:?\s+)ret\b', r'\1rtn', text))
            rc, said = run(rcasm, '-l', '-v', '-x', '-d1802', *(['-DELFOS'] if 'DELFOS' in makefile else []), stem, cwd=folder)
        else:
            for f in os.listdir(folder):                # (the assembler's later versions want a # there)
                if f.endswith('.asm'):
                    t = open(os.path.join(folder, f), encoding='latin-1').read()
                    if f == source and '.op "' not in t:
                        t = MACROS + t                  # (an earlier version of the assembler knew PUSH and MOV by itself)
                    open(os.path.join(folder, f), 'w', encoding='latin-1').write(re.sub(r'(?m)^include\b', '#include', t))
            rc, said = run(asm02, '-l', '-L', *(['-DELFOS'] if 'DELFOS' in makefile else []), source, cwd=folder)
        out = os.path.join(folder, stem + '.prg')
        errors = [x for x in said.split('\n') if re.search(r'\*\*\* ?ERROR|^Errors +: [1-9]|^[1-9]\d* Errors', x)]
        if how.only:
            print(said[-6000:])
        if errors or said == 'it never ends' or not os.path.exists(out):
            return path, None, errors[:3] or said[-300:]
        file = program(rows(open(out).read()))
        os.makedirs(os.path.dirname(kept), exist_ok=True)
        open(kept, 'wb').write(file)
        return path, file, ''

    with ThreadPoolExecutor(4) as pool:
        for path, file, why in pool.map(make, wanted.items()):
            if file is None:
                bad.append((path, why))
                continue
            disk.write(path, file, elfos.EXECUTABLE)
            print(f'{len(file):6} {path}')
    for path, why in bad:
        print('NOT MADE:', path, why)
    for path, data in ours():
        folder = os.path.dirname(path)
        if disk.find(folder) is None:
            disk.mkdir(folder)
        disk.write(path, data)
        print(f'{len(data):6} {path}')
    wrong = disk.check()
    assert not wrong, wrong
    import gzip
    open(os.path.join(places.ELF, 'elfos.disk.gz'), 'wb').write(gzip.compress(bytes(disk.d), 9, mtime=0))


if __name__ == '__main__':
    main()
