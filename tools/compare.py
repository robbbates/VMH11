#!/usr/bin/env python3
"""Prove the fast model (tools/model.c) against the fuse files (tools/sim.py).

    python3 tools/compare.py

Both run the same ROM from the same RAM, and after every step PC, MAR, A, the carry
and the step's number must be the same in both. tools/sim.py does about 5,000 steps a
second, so each run here is a few thousand steps: enough to go through every kind of
instruction many times, with RAM full of junk to start from.

The first runs have no program at all: the ROM is 16K of random bytes, but only bytes that are the
code of some instruction. So wherever a jump goes it finds one, and every code there is gets run,
in any order. (What the machine does with the other codes is not defined, and the model stops at one.)
After that comes each ROM that has been moved to this instruction set.
"""
import multiprocessing
import os
import random
import subprocess
import sys
import tempfile

import harness_vmh11
import places
import sim
import steps

HERE = os.path.dirname(os.path.abspath(__file__))
MODEL = harness_vmh11.MODEL


def fuse_states(rom, ram, typed, steps):
    """What the fuse files do: what MAR, A and the carry woke up holding, then a line for each step."""
    m = sim.Machine(typed, rom if isinstance(rom, str) else bytes(rom))
    m.silence = not isinstance(rom, str)
    m.ram = list(ram)
    low, high = m.chips['ALUL'], m.chips['ALUH']
    bits = [(low, sim.pin_of(low, f'D{i}')) for i in range(4)] + [(high, sim.pin_of(high, f'D{i}')) for i in range(4, 8)]

    def state():
        m.settle()
        a = sum(chip.reg[pin] << i for i, (chip, pin) in enumerate(bits))
        return m.number('PC', 14), m.number('A', 16), a, int(m.net['CY']), m.number('S', 6)
    start = state()
    out = []
    for _ in range(steps):
        m.step()
        out.append('%03X %04X %02X %d %d' % state())
    return start[1:4], out


def model_states(rom, ram, typed, steps, woke):
    with tempfile.NamedTemporaryFile(delete=False) as f, tempfile.NamedTemporaryFile(delete=False) as image:
        f.write(bytes(ram))
        if not isinstance(rom, str):
            image.write(bytes(rom))
    try:
        path = places.rom(rom + '.bin') if isinstance(rom, str) else image.name
        run = subprocess.run([MODEL, 'trace', path, f.name, str(steps), typed] + [str(v) for v in woke],
                             capture_output=True, check=True)
    finally:
        os.unlink(f.name)
        os.unlink(image.name)
    return run.stdout.decode().split('\n')[:steps]


def compare(rom, typed, steps, text=b'', at=0, also=()):
    """Run both for some steps. text is put in RAM at an address first (a program), and
    also is more (address, byte) pairs to put there."""
    ram = bytearray(random.randrange(256) for _ in range(65536))
    ram[at:at + len(text)] = text
    for address, byte in also:
        ram[address] = byte
    woke, fuses = fuse_states(rom, ram, typed, steps)
    model = model_states(rom, ram, typed, steps, woke)
    for i, (f, m) in enumerate(zip(fuses, model)):
        if f != m:
            raise RuntimeError(f'{rom if isinstance(rom, str) else "random bytes"}: step {i + 1} differs. Fuses: {f}. Model: {m}. (PC MAR A carry step)')
    return steps, any(int(f.split()[0], 16) >= 0x2000 for f in fuses)      # did it run in the ROM's upper half?


def one(job):
    """One comparison, with junk of its own in RAM."""
    seed, rom, *rest = job
    random.seed(seed)
    if rom is None:
        used = [i for i, c in enumerate(steps.by_code()) if c]
        rom = bytes(random.choice(used) for _ in range(16384))
    return compare(rom, *rest)


if __name__ == '__main__':
    harness_vmh11.build()
    jobs = [('random instructions for a ROM', (seed, None, 'AB', 4000)) for seed in range(24)]
    if os.path.exists(places.rom('b8script.json')):
        symbols = harness_vmh11.symbols()
        prog = symbols['PROG']
        # The editor clears the program at power-on, and keeps it after a reset. It tells the two
        # apart by its own table of handlers, so put the two bytes it looks at in RAM: then it
        # takes this for a reset, and the program that is put in RAM here stays.
        kept = [(0x100 + ord('!'), symbols['H_STORE'] & 255), (0x100 + ord('"'), symbols['H_QUOTE'] & 255)]
        texts = (b'1i! 1( i@# " "$ i@1+:i! 11<)', b'[F :1>( :1-F* 0)] 7F#', b'7~ 2/%#" "$# 300 300*# 5x! 3x^#',
                 b'0( "(]" 1#)" "$ 1("x)"$0) 9{1}+#', b'4_x! 258x@! x@,# x@1+,# 65x@. x@@# 12345~#')
        jobs += [('b8script', (n, 'b8script', '\x07', 30000, text + b'\0', prog, kept)) for n, text in enumerate(texts)]     # Ctrl-G: the editor runs it
        # and the editor's own keys: a line typed with the arrows, Ctrl-E, Ctrl-W, and a utility
        jobs += [('b8script', (n, 'b8script', typed, 60000)) for n, typed in enumerate(('1 ac\x1b[Db\r1\x05\x08x\r\x17', '1 (\r2\x10'))]
    if os.path.exists(places.rom('basic.bin')):
        # power-on and then a session: 300,000 steps are enough for each of them to be done
        jobs += [('basic', (n, 'basic', line + '\r', 300000)) for n, line in enumerate((
            'PRINT 7/-2;10 MOD 3,"OK"', 'FOR I=1 TO 3:A(I)=I*I:NEXT:PRINT A(2);LEFT$("HELLO",2)+CHR$(33)',
            '10 GOSUB 30:PRINT RND(6):END\r30 A$=STR$(-5)+"X":PRINT LEN(A$);A$=" -5X":RETURN\rRUN'))]
    with multiprocessing.Pool() as pool:
        results = pool.map(one, [job for _, job in jobs], chunksize=1)
    for name in dict.fromkeys(name for name, _ in jobs):
        mine = [r for r, (n, _) in zip(results, jobs) if n == name]
        print(f'{name}: the model and the fuses agree at every one of {sum(n for n, _ in mine):,} steps'
              + (', some of them above $2000' if any(high for _, high in mine) else ''))
