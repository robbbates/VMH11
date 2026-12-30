"""Run a B8Script program on VMH11: the ROM in b8script.bin on
the fast model, tools/model.c.

It has the interface of B8Script's own harnesses (harness_c.py and the others), so
that its test suite can drive it: Run(prog, inp, timed=...).run() gives the output,
and the run keeps .ended ('exit', 'needkey' or 'budget'), .looks (how often the
keyboard was looked at), .steps (the steps the run took) and .ns.

The program text is put in RAM at PROG with a NUL after it, as the ROM's loader leaves
it, and the loader itself is stepped over. With typed=True nothing is put in RAM: the
text is typed at the loader, with Ctrl-Z after it, and what the loader shows is in
the output too.
With typed='keys' the input is a session at the editor, key for key, and the run goes on
until no key is left. A byte $FF among those keys is the reset button. woke=True puts the
program text in RAM all the same, as what RAM happened to hold at power-on.
Keys are typed as a person types them: only when the program is waiting for one. Keys
in `timed`, a list of (n, keys), are pressed once n characters have been printed,
whatever the program is doing.
"""
import json
import os
import subprocess
import threading

import places
import steps

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..')
MODEL = os.path.join(ROOT, 'build', 'model')
RETBYTE = 0             # what the hex loader writes after its bytes: nothing here can run them


def build():
    """Compile the model, if it is older than its source or than the table of steps it is made with."""
    source = os.path.join(HERE, 'model.c')
    header = steps.write_header()
    if not os.path.exists(MODEL) or os.path.getmtime(MODEL) < max(os.path.getmtime(source), os.path.getmtime(header)):
        subprocess.run(['cc', '-O2', '-o', MODEL, source], check=True)


def watched(rom):
    """Have the model watch what tools/asm.py worked out by itself: that nothing uses MAR after a form it chose,
    and that no way back is written over while it is needed. Gives what to add to the model's environment."""
    if os.environ.get('MODEL_PROFILE') or model_for(rom) != MODEL:
        return {}
    source = places.rom(rom + '.json')
    path = os.path.join(ROOT, 'build', os.path.basename(rom) + '.watch')
    if not os.path.exists(path) or os.path.getmtime(path) < os.path.getmtime(source):
        with open(f'{path}.{os.getpid()}.{threading.get_ident()}', 'w') as f:       # (several tests may be at this at once)
            f.write(''.join(line + '\n' for line in json.load(open(source))['watch']))
        os.replace(f.name, path)
    return {'MODEL_WATCH': path}


def faults(stderr):
    """What the model says is wrong, whatever the program: see the top of tools/model.c."""
    return [line for line in stderr.decode().split('\n') if line.startswith('fault:')]


def model_for(rom):
    """The model that runs a ROM. A ROM of another commit, which tools/same.py builds in build/old,
    runs on that commit's own model: the machine may have changed since."""
    old = os.path.join(ROOT, 'build', 'old', 'model')
    return old if os.path.normpath(rom).startswith(os.path.join('..', 'build', 'old')) and os.path.exists(old) else MODEL


def symbols(name='b8script'):
    return json.load(open(places.rom(name + '.json')))['symbols']


def plat(name='b8script'):
    """The build's own addresses, for B8Script's ref.py."""
    s = symbols(name)
    return dict(prog_at=s['PROG'], let=s['LET'], linebuf=s['LINEBUF'], heaplim=s['HEAPLIM'], vcell=s['VFLAGS'],
                short=False)                      # a checked build gives the full report


class Run:
    def __init__(self, prog, inp=b'', timed=(), maxsteps=4_000_000_000, rom='b8script', typed=False, woke=False):
        self.prog, self.inp, self.timed, self.maxsteps, self.rom = bytes(prog), bytes(inp), list(timed), maxsteps, rom
        self.typed, self.woke = typed, woke

    def run(self):
        s = symbols(self.rom)
        flags = (self.typed == 'keys') + 2 * bool(self.woke)
        parts = [b'%d %d %d\n' % (flags, self.maxsteps, len(self.timed))]
        for n, k in self.timed:
            k = bytes([k]) if isinstance(k, int) else bytes(k)
            parts += [b'%d %d\n' % (n, len(k)), k]
        inp = self.inp
        exit_at = s['EXIT']
        if self.typed == 'keys':                # a session at the editor: the keys as they are, and it
            exit_at = 0xFFFF                    #   goes on past the end of a run, until no key is left
        elif self.typed and 'EDIT' in s:          # to the editor: Ctrl-R, the text, Ctrl-Z, then Ctrl-G to run it
            inp = b'\x12' + self.prog + b'\x1a\x07' + inp
        elif self.typed:                        # to the loader: the text, then Ctrl-Z
            inp = self.prog + b'\x1a' + inp
        parts += [b'%d %d\n' % (len(self.prog), len(inp)), self.prog, inp]
        path = places.rom(self.rom + '.bin')
        loader = 0 if self.typed else s['LOADER']
        p = subprocess.run([model_for(self.rom), 'run', path, str(s['KEY']), str(exit_at), str(s['PROG']), str(loader), str(s['START'])],
                           input=b''.join(parts), capture_output=True, env=dict(os.environ, **watched(self.rom)))
        if p.returncode or faults(p.stderr):
            raise RuntimeError(f'model: exit {p.returncode}: {p.stderr[-300:]!r}')
        head, rest = p.stdout.split(b'\n', 1)
        ended, looks, n, ns = head.split()
        self.ended, self.looks, self.ns = ended.decode(), int(looks), int(ns)
        self.steps = int(next(line for line in p.stderr.split(b'\n') if line.isdigit()))
        self.out = rest[:int(n)]
        return self.out
