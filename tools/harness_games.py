#!/usr/bin/env python3
"""Run a game's ROM on the model, for tools/test_reversi.py and tools/test_chess.py: keys go in, and a terminal that knows only
the codes of docs/editor.md shows what comes out. Any routine of the ROM can be called by itself too (tools/games_bench.c)."""
import copy
import ctypes
import json
import os
import shutil
import subprocess

import harness_vmh11 as harness
import places
from test_editor import Terminal

ROOT = harness.ROOT
CLOCK = 7372800
FE = 0xFE00


def library(second=''):
    """Compile the bench, if it is older than its source, the model's or the table of steps. Each process has its own of what
    the library holds. For two machines in one process there has to be a second copy of the file: `second` is its name."""
    harness.build()
    sources = [os.path.join(ROOT, 'tools', n) for n in ('games_bench.c', 'model.c')] + [os.path.join(ROOT, 'build', 'steps.h')]
    path = os.path.join(ROOT, 'build', 'games_bench.so')
    if not os.path.exists(path) or os.path.getmtime(path) < max(map(os.path.getmtime, sources)):
        subprocess.run(['cc', '-O2', '-shared', '-fPIC', '-o', f'{path}.{os.getpid()}', sources[0]], check=True)
        os.replace(f'{path}.{os.getpid()}', path)
    if second:
        copy = f'{path[:-3]}_{second}_{os.getpid()}.so'
        shutil.copy(path, copy)
        lib = ctypes.CDLL(copy)
        os.remove(copy)
    else:
        lib = ctypes.CDLL(path)
    lib.gb_start.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_int]
    lib.gb_send.argtypes = [ctypes.c_char_p, ctypes.c_size_t]
    lib.gb_until.argtypes = [ctypes.POINTER(ctypes.c_uint), ctypes.c_int, ctypes.c_ulonglong]
    lib.gb_steps.argtypes = [ctypes.c_ulonglong]
    lib.gb_call.argtypes = [ctypes.c_uint, ctypes.c_uint, ctypes.c_ulonglong]
    lib.gb_until.restype = lib.gb_call.restype = ctypes.c_longlong
    lib.gb_now.restype = ctypes.c_ulonglong
    lib.gb_ram.restype = lib.gb_out.restype = ctypes.c_void_p
    lib.gb_out_len.restype = lib.gb_size.restype = ctypes.c_size_t
    lib.gb_save.argtypes = lib.gb_load.argtypes = [ctypes.c_void_p]
    for f in ('gb_lost', 'gb_faults'):
        getattr(lib, f).restype = ctypes.c_long
    return lib


class Machine:
    def __init__(self, rom, seed=1, folder=None, second=''):
        """The ROM as it is in banks/, or an older or another one: `folder` has its .bin and .json."""
        self.lib = library(second)
        if folder:                      # (nothing is watched then: that was done when it was tested)
            binary, watch = os.path.join(folder, rom + '.bin'), os.devnull
            self.s = json.load(open(os.path.join(folder, rom + '.json')))['symbols']
        else:
            binary, watch = places.rom(rom + '.bin'), harness.watched(rom)['MODEL_WATCH']
            self.s = harness.symbols(rom)
        self.lib.gb_start(binary.encode(), watch.encode(), seed)
        self.ram = ctypes.cast(self.lib.gb_ram(), ctypes.POINTER(ctypes.c_uint8 * 65536)).contents
        self.terminal = Terminal(False)
        self.sent = 0

    def cell(self, name):
        return self.ram[FE + self.s[name]]

    def set(self, name, value):
        self.ram[FE + self.s[name]] = value

    def page(self, name, n=256):
        at = self.s[name] << 8
        return self.ram[at:at + n]

    def key(self, data):
        self.lib.gb_send(data if isinstance(data, bytes) else data.encode(), len(data))

    def show(self):
        """What was sent goes to the terminal."""
        n = self.lib.gb_out_len()
        self.terminal.feed(ctypes.string_at(self.lib.gb_out(), n) if n else b'')
        self.sent += n
        self.lib.gb_out_clear()

    def steps(self, n):
        self.lib.gb_steps(int(n))
        self.show()
        self.right()

    def until(self, *names, most=200 * CLOCK):
        at = (ctypes.c_uint * len(names))(*[self.s[n] for n in names])
        n = self.lib.gb_until(at, len(names), int(most))
        self.show()
        self.right()
        return n

    def right(self):
        assert not self.lib.gb_faults(), 'the model found a fault: see above'
        assert not self.lib.gb_lost(), f'{self.lib.gb_lost()} keys were lost'

    def call(self, name, most=10 * CLOCK, back=None):
        n = self.lib.gb_call(self.s[name], self.s['R_' + (back or name)], int(most))
        assert n >= 0, f'{name} did not come back'
        return n

    def jump(self, name):
        """The ROM goes on from there."""
        self.lib.gb_jump(self.s[name])

    def keep(self):
        """All of the machine's state and the terminal's, for back()."""
        self.show()
        kept = ctypes.create_string_buffer(self.lib.gb_size())
        self.lib.gb_save(kept)
        self.show()                         # (gb_save runs on to the end of the instruction)
        return kept, copy.deepcopy(self.terminal)

    def back(self, kept):
        self.lib.gb_load(kept[0])
        self.lib.gb_out_clear()
        self.terminal = copy.deepcopy(kept[1])
