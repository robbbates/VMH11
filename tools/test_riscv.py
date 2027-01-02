#!/usr/bin/env python3
"""The RISC-V in its ROM bank: riscv.bin in the machine's model, held to a second RISC-V in C at every instruction. test_rvcc.py has the rest of the ROM.

    python3 tools/test_riscv.py                 every test
    python3 tools/test_riscv.py fuzz [N]        instructions made up at random, N million on each of four seeds (1)
    python3 tools/test_riscv.py third           is the second RISC-V right? It is held to Unicorn's
    python3 tools/test_riscv.py programs        the four programs in tests/speed, to their right answers
    python3 tools/test_riscv.py speed           the same, and how long they take, and the steps of each instruction and each routine
    python3 tools/test_riscv.py load            the ROM's loader, and the same rewriting in C, on 600,000 instructions

It needs a C compiler, and: pip install ziglang pyelftools unicorn. The four programs are other people's. They are looked for in the folder $RISCV_PROGRAMS, or in
banks/computers/riscv/ext/, which git does not see: clones of rswier/c4, nayuki/QR-Code-generator, kokke/tiny-AES-c and madler/zlib.
"""
import json
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path[:0] = [HERE, os.path.join(ROOT, 'banks', 'computers', 'riscv', 'tests', 'speed')]
import places                                           # noqa: E402
import programs                                         # noqa: E402
import steps                                            # noqa: E402

HOME = places.folder('riscv')
B = os.path.join(HOME, 'build')
EXT = os.environ.get('RISCV_PROGRAMS', os.path.join(HOME, 'ext'))
CLOCK = 7372800


def assemble(name, *flags):
    """The ROM, in build/, and its labels for the bench."""
    out = os.path.join(B, name)
    subprocess.run([sys.executable, os.path.join(HERE, 'asm.py'), places.rom('riscv.asm'), '--name', out, *flags], check=True, stdout=subprocess.DEVNULL)
    names = json.load(open(out + '.json'))['symbols']
    open(out + '.cfg', 'w').write(''.join(f'{k}={v}\n' for k, v in names.items()))
    return out


def setup():
    os.makedirs(B, exist_ok=True)
    steps.write_header()
    subprocess.run(['cc', '-O3', '-w', '-o', os.path.join(B, 'bench'), os.path.join(HERE, 'riscv_bench.c')], check=True)
    return assemble('riscv', '--set', 'STDISK')


def bench(what, rom, *args):
    run = subprocess.run([os.path.join(B, 'bench'), what, rom + '.bin', rom + '.cfg', *map(str, args)], capture_output=True, text=True)
    assert run.returncode == 0, run.stdout[-500:] + run.stderr
    return [line.split() for line in run.stdout.splitlines()]


def four(rom, cpu='generic_rv32+m'):
    """The four programs: {name: what the bench counted}."""
    if not os.path.isdir(os.path.join(EXT, 'c4')):
        return None

    def one(name):
        image = os.path.join(B, name.split(',')[0].replace(' ', '-') + '.img')
        where = programs.build(EXT, name, cpu, image)
        got = bench('run', rom, image, where['entry'], where['code0'], where['code1'])
        d = dict(a0=int(got[0][1]), instructions=int(got[1][1]), steps=int(got[2][1]), where=where)
        d['loading'] = int(got[3][1])
        d['form'] = {g[1]: tuple(map(int, g[2:])) for g in got if g[0] == 'form'}
        d['kind'] = {g[1]: tuple(map(int, g[2:])) for g in got if g[0] == 'kind'}
        assert d['a0'] == programs.PROGRAMS[name][3], f'{name}: the answer is {d["a0"]}'
        return d
    with ThreadPoolExecutor(4) as pool:
        return dict(zip(programs.PROGRAMS, pool.map(one, programs.PROGRAMS)))


def average(runs, what):
    """Each program counts the same: what share of the instructions, and how many steps each takes."""
    out = {}
    for d in runs.values():
        for name, (n, took, least, most) in d[what].items():
            a = out.setdefault(name, [0, 0, 1 << 60, 0])
            a[0] += n / d['instructions'] / len(runs)
            a[1] += took / d['instructions'] / len(runs)
            a[2], a[3] = min(a[2], least), max(a[3], most)
    return sorted(out.items(), key=lambda kv: -kv[1][1])


def report(rom):
    runs = four(rom)
    if not runs:
        return print('left out: the four programs are not there')
    print(f'{"":14}{"instructions":>13}{"steps each":>12}{"seconds":>9}{"code":>8}{"all":>8}')
    for name, d in runs.items():
        print(f'{name:14}{d["instructions"]:13,}{d["steps"] / d["instructions"]:12.1f}{d["steps"] / CLOCK:9.2f}{d["where"]["code1"] - 0x100:8,}{d["where"]["size"] + d["where"]["bss"]:8,}')
    mean = sum(d['steps'] / d['instructions'] for d in runs.values()) / len(runs)
    print(f'the mean of the four: {mean:.1f} steps, {CLOCK / mean:,.0f} instructions a second')
    return runs


def speed(rom):
    runs = report(rom)
    for what in 'kind', 'form':
        print(f'\n{what:8}{"share":>7}{"steps":>8}{"least":>7}{"most":>7}{"of all time":>13}')
        rows = average(runs, what)
        total = sum(a[1] for _, a in rows)
        for name, (share, took, least, most) in rows:
            print(f'{name:8}{100 * share:6.2f}%{took / share:8.1f}{least:7}{most:7}{100 * took / total:12.1f}%')


def fuzz(rom, millions=1):
    with ThreadPoolExecutor(4) as pool:
        got = list(pool.map(lambda s: bench('fuzz', rom, s, int(millions * 1e6)), range(1, 5)))
    met = {g[1] for run in got for g in run if g[0] == 'form'}
    ends = [sum(int(run[0][1 + i]) for run in got) for i in range(5)]
    asm = json.load(open(rom + '.json'))['symbols']
    print(f'fuzz      {4 * millions} million instructions as the reference does them, by {len(met)} routines. '
          f'{ends[1]:,} were ecall, {ends[2]:,} were none, {ends[4]:,} jumped to no code')
    return met, asm


def third():
    """The reference against Unicorn: the same made-up instructions, by way of a small C program that prints what the reference makes of each."""
    from unicorn import Uc, UC_ARCH_RISCV, UC_MODE_RISCV32, UcError
    from unicorn.riscv_const import UC_RISCV_REG_X0, UC_RISCV_REG_PC
    import random
    source = r'''
#include <stdio.h>
#include <string.h>
#include "riscv_ref.h"
int main(void) { unsigned w, n = 0; vlimit = 0xFB00; vcode0 = 0; vcode1 = 0xFB00;
    while (fread(&w, 4, 1, stdin) == 1) {
        fread(V.x, 4, 32, stdin); V.pc = 0x4000; for (int i = 0; i < 65536; i++) vmem[i] = i * 7 + (i >> 8); memcpy(vmem + 0x4000, &w, 4);
        int end = v_step(); fwrite(&end, 4, 1, stdout); fwrite(&V, 4, 33, stdout);
        unsigned sum = 0; for (int i = 0; i < 65536; i++) sum = sum * 31 + vmem[i]; fwrite(&sum, 4, 1, stdout); } }'''
    exe = os.path.join(B, 'third')
    subprocess.run(['cc', '-O2', '-w', '-I' + HERE, '-x', 'c', '-', '-o', exe], input=source, text=True, check=True)
    import struct
    rnd = random.Random(5)
    hard = [0, 1, 2, 0x7F, 0x80, 0xFF, 0x7FFF, 0x8000, 0xFFFF, 0x10000, 0x7FFFFFFF, 0x80000000, 0x80000001, 0xFFFFFFFF, 0xFFFFFF00]
    tests = []
    for _ in range(20000):
        op = rnd.choice([0x13, 0x13, 0x33, 0x33, 0x33, 0x03, 0x23, 0x63, 0x6F, 0x67, 0x37, 0x17])
        w = rnd.getrandbits(32) & ~127 | op
        if op == 0x33:
            w = w & 0x1FFFFFF | rnd.choice([0, 1, 1, 0x20]) << 25
        if op == 0x13 and w >> 12 & 3 == 1:
            w = w & 0x1FFFFFF | rnd.choice([0, 0x20]) << 25
        x = [0] + [rnd.choice(hard) if rnd.random() < .5 else rnd.getrandbits(32) for _ in range(31)]
        if op in (3, 0x23) and w >> 15 & 31:
            x[w >> 15 & 31] = rnd.randrange(0x5000, 0xE000)
        tests.append((w, x))
    data = b''.join(struct.pack('<I32I', w, *x) for w, x in tests)
    out = subprocess.run([exe], input=data, capture_output=True, check=True).stdout
    u = Uc(UC_ARCH_RISCV, UC_MODE_RISCV32)
    u.mem_map(0, 0x10000)
    clean = bytes((i * 7 + (i >> 8)) & 255 for i in range(65536))
    compared = refused = 0
    for k, (w, x) in enumerate(tests):
        end, *regs = struct.unpack_from('<i33I', out, k * 140)
        total = struct.unpack_from('<I', out, k * 140 + 136)[0]
        u.mem_write(0, clean)
        u.mem_write(0x4000, struct.pack('<I', w))
        u.ctl_remove_cache(0x4000, 0x4004)
        for r in range(1, 32):
            u.reg_write(UC_RISCV_REG_X0 + r, x[r])
        try:
            u.emu_start(0x4000, 0xFFFFFFFF, count=1)
        except UcError:
            assert end, f'{w:08X}: Unicorn does not do it, and the reference does'
            refused += 1
            continue
        if end == 2:
            raise AssertionError(f'{w:08X}: the reference says that it is no instruction, and Unicorn does it')
        if end:                                     # a jump to where Unicorn has memory or a compressed instruction could be, or a load above LIMIT
            continue
        got = [u.reg_read(UC_RISCV_REG_X0 + r) for r in range(32)] + [u.reg_read(UC_RISCV_REG_PC)]
        assert got == regs, f'{w:08X}: {[(i, hex(a), hex(b)) for i, (a, b) in enumerate(zip(got, regs)) if a != b]}'
        if w & 127 == 0x23:
            s = 0
            for byte in u.mem_read(0, 65536):
                s = (s * 31 + byte) & 0xFFFFFFFF
            assert s == total, f'{w:08X}: the store'
        compared += 1
    print(f'third     {compared:,} instructions as Unicorn does them, and {refused:,} that neither does')


if __name__ == '__main__':
    what = sys.argv[1] if len(sys.argv) > 1 else ''
    rom = setup()
    if what in ('', 'third'):
        third()
    if what in ('', 'load'):
        print(f'load      600,000 made-up instructions, rewritten as tools/riscv_load.h does it: {bench("load", rom, 1, 40)[0][1]} steps each')
    if what in ('', 'fuzz'):
        fuzz(rom, float(sys.argv[2]) if len(sys.argv) > 2 else 1)
    if what in ('', 'programs'):
        report(rom)
    if what == 'speed':
        speed(rom)
