#!/usr/bin/env python3
"""The whole board in a fast simulator that runs the real fuses, and in which any wire can be broken.

    python3 tools/bench.py                          the test ROM on a good board: what the terminal shows
    python3 tools/bench.py --no U10                 the same, with no RAM in its socket
    python3 tools/bench.py --bank 29 --only U1,U2,U3,U4,U7,U8,U9      the third one, in ROM bank 29
    python3 tools/bench.py --bank 30 --only U1,U2,U3,U4,U9      the second one, in ROM bank 30
    python3 tools/bench.py --bank 31 --only U1,U2,U3,U4,U9      the free run: how often each line rises
    python3 tools/bench.py --stuck A9:0             a wire of the board held low (or :1, high)
    python3 tools/bench.py --cut U10.26             one leg that makes no contact
    python3 tools/bench.py --join U10.26,U10.27     two legs joined by solder
    python3 tools/bench.py --swap U5,U6             two GALs in each other's sockets
    python3 tools/bench.py --keys k                 keys to type when it has started
    python3 tools/bench.py --guest 1:A5             a chip on the header that never lets go of the bus: see bench.c
    python3 tools/bench.py --prove                  hold this board against tools/model.c, step by step
    python3 tools/bench.py --float 1 --fight 1      an open input reads 1, and high wins a fight: see bench.c

tools/break.py uses this to try every fault there is. bench.c, beside this file, says how a
broken wire is treated. It needs a C compiler. About a million steps a second.
"""
import argparse
import collections
import hashlib
import json
import os
import random
import subprocess
import sys
import tempfile

import fuses
import kicad_design
import places
import sim
import steps

HERE = os.path.dirname(os.path.abspath(__file__))
FLASH = places.rom('power-up.bin')                                      # the test ROM in ROM bank 28, and the free runs behind it
OTHERS = ['ROM', 'RAM', 'UART']                                         # after the eight GALs, in bench.c's order
REFS = [kicad_design.GAL_REFS[name] for name in sim.CHIPS] + ['U9', 'U10', 'U11']
NAME = dict(zip(REFS, sim.CHIPS + OTHERS))


def plain(net):
    """A net's name on the schematic, as the wires are called here."""
    net = net.strip('~{}') if net.startswith('~') else net
    return {'+5V': 'VCC', 'CLKD_OUT': 'CLKD', 'CLKD_EXT': 'CLKD',                    # (R1 and R9 are taken for wires,
            'RA13': 'A13', 'RA14': 'A14', 'RA15': 'A15', 'RA16': 'GND', 'RA17': 'VCC', 'RA18': 'GND'}.get(net, net)      # and there is no MMU, but the three jumpers)


def wires():
    """The names of all nodes, in the order of their numbers, and legs: {(ref, pin): net's name}."""
    chips = [fuses.Fuses(name) for name in sim.CHIPS]
    names = sorted({w for c in chips for w in c.wire.values()} - {'GND', 'VCC', 'NC'})      # as fuses.as_c numbers them
    legs = {}
    for ref, c in zip(REFS, chips):
        legs.update({(ref, pin): wire for pin, wire in c.wire.items()})
    for ref in REFS[8:]:
        legs.update({(ref, pin): plain(net) if net else 'NC' for pin, (_, net, _) in kicad_design.CHIPS[ref][3].items()})
    legs.update({('J4', pin): plain(net) for pin, net in kicad_design.SMALL['J4'][3].items()})
    more = {w for w in legs.values()} | {'RESET', 'CLK', 'RST', 'CTS', 'SIN'}
    banks = [f'BANK{i}' for i in range(5)]
    names += banks + sorted(more - set(names) - set(banks))
    return chips, names, legs


CHIP_LIST, NODES, LEGS = wires()
NUMBER = {name: i for i, name in enumerate(NODES)}
FETCH = steps.table()['FETCH'].number


def build():
    """Compile the simulator, once for each version of what it is made from."""
    table = [[NUMBER['NC']] * 45 for _ in REFS]
    for (ref, pin), wire in LEGS.items():
        if ref in REFS:
            table[REFS.index(ref)][pin] = NUMBER[wire]
    drives = [[0] * 24 for _ in REFS[:8]]
    for i, c in enumerate(CHIP_LIST):
        for pin, _, _, _, enable in c.outputs:
            drives[i][pin] = 2 if enable else 1                         # 2: only now and then
    a_legs = ', '.join(str(next(pin for pin, *_ in CHIP_LIST[sim.CHIPS.index('ALUL' if i < 4 else 'ALUH')].outputs if LEGS['U5' if i < 4 else 'U6', pin] == f'D{i}')) for i in range(8))
    rows = lambda t: ',\n'.join('{' + ','.join(map(str, r)) + '}' for r in t)
    source = '\n'.join([
        '#include <stdint.h>',
        f'#define MAXN {len(NODES) + 8}',                                # (and a few for legs that are cut)
        'static uint8_t v[MAXN], cx[MAXN], lo[MAXN], hi[MAXN], node[MAXN], L[11][45]; static int rclk_ok;',
        '#define PIN(chip, pin, w) v[L[chip][pin]]',
        '#define DRIVE(chip, pin, w, value) ADD(L[chip][pin], (value) & 1)',
        '#define ADD(n, x) do { int n_ = (n), x_ = (x); if (cx[n_]) { if (x_) hi[n_] = 1; else lo[n_] = 1; } else v[n_] = x_; } while (0)',
        '#define NODE_OF(w) node[w]',
        fuses.as_c(CHIP_LIST),
        'enum { ' + ', '.join(f'N_{n} = {i}' for i, n in enumerate(NODES)) + f', NETS = {len(NODES)} }};',
        f'static const uint8_t WIRED[11][45] = {{{rows(table)}}};',
        f'enum {{ FETCH = {FETCH} }}; static const int A_LEG[8] = {{{a_legs}}};',
        f'static const uint8_t DRIVES[8][24] = {{{rows(drives)}}};',
        open(os.path.join(HERE, 'bench.c')).read()])
    folder = os.path.join(tempfile.gettempdir(), 'vmh11-bench')
    os.makedirs(folder, exist_ok=True)
    program = os.path.join(folder, hashlib.sha256(source.encode()).hexdigest()[:16])
    if not os.path.exists(program):
        mine = f'{program}-{os.getpid()}'                               # (two may be doing this at once)
        with open(mine + '.c', 'w') as f:
            f.write(source)
        subprocess.run(['cc', '-O3', '-march=native', '-w', '-o', mine, mine + '.c'], check=True)
        os.replace(mine, program)
    return program


def leg(text):
    ref, pin = text.split('.')
    return ref, int(pin)


def words(stuck=(), cut=(), join=(), swap=(), gone=(), **more):
    """What bench.c is told. stuck: ('A9', 0). cut: 'U10.26'. join: ('U10.26', 'U10.27'). swap: ('U5', 'U6')."""
    out = [f'stuck={NUMBER[net]}:{level}' for net, level in stuck]
    out += [f'cut={REFS.index(leg(x)[0])}.{leg(x)[1]}' for x in cut]
    out += [f'join={NUMBER[LEGS[leg(a)]]},{NUMBER[LEGS[leg(b)]]}' for a, b in join]
    out += [f'swap={REFS.index(a)},{REFS.index(b)}' for a, b in swap]
    out += [f'gone={REFS.index(x)}' for x in gone]
    out += [f'{key}={value}' for key, value in more.items()]
    return ' '.join(out)


class Bench:
    """One running simulator. ask() gives it a line and returns its answer."""

    def __init__(self, flash=FLASH):
        self.process = subprocess.Popen([build(), flash], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)

    def ask(self, line):
        self.process.stdin.write(line + '\n')
        self.process.stdin.flush()
        return json.loads(self.process.stdout.readline())


def prove():
    """The good board, with a flash of its own, and tools/model.c: PC, MAR, A, the carry and the step's number are the same after every step.
    The same runs as tools/compare.py, but longer, and with the board's own legs between the fuses. And then each ROM that is in the flash,
    from the power switch on, with a few keys typed at it."""
    import compare
    import harness_vmh11
    harness_vmh11.build()
    symbols, rng = harness_vmh11.symbols(), random.Random(5)
    kept = [(symbols['MARK'], ord('8')), (symbols['MARK'] + 1, ord('S'))]     # (see compare.py)
    codes = [i for i, c in enumerate(steps.by_code()) if c]
    jobs = [('random instructions', bytes(rng.choice(codes) for _ in range(16384)), 'AB', 100_000, b'', 0, ()) for _ in range(20)]
    jobs += [('B8Script', None, typed, 1_000_000, text, symbols['PROG'], kept if text else ())
             for typed, text in (('\x07', b'1i! 1( i@# " "$ i@1+:i! 11<)\0'), ('\x07', b'2/%#" "$# 300 300*# 5x! 3x^#\0'), ('1 ac\x1b[Db\r1\x05\x08x\r\x17', b''))]
    b8script = open(places.rom('b8script.bin'), 'rb').read().ljust(16384, b'\xff')
    flash = open(places.rom('flash.bin'), 'rb').read()
    for bank in range(31):                                              # (31 is the test ROM, for the board's own UART)
        rom = flash[bank * 16384:(bank + 1) * 16384]
        if rom.strip(b'\xff'):
            jobs.append((f'ROM bank {bank}', rom, '1+2\r A\r', 600_000, b'', 0, ()))
    done = collections.Counter()
    with tempfile.TemporaryDirectory() as folder:
        flash, image, states = (os.path.join(folder, name) for name in ('flash', 'ram', 'states'))
        for name, rom, typed, count, text, at, also in jobs:
            bank = rng.randrange(32)                                    # (any ROM bank: this tries the toggles too)
            with open(flash, 'wb') as f:
                f.write(rng.randbytes(16384 * bank) + (rom or b8script) + rng.randbytes(16384 * (31 - bank)))
            ram = bytearray(rng.randbytes(65536))
            ram[at:at + len(text)] = text
            for address, byte in also:
                ram[address] = byte
            open(image, 'wb').write(ram)
            Bench(flash).ask(words(bank=bank, plain=1, ram=image, states=states, steps=count, seed=rng.randrange(1, 1 << 30), keys=typed.encode('latin1').hex()))
            woke, *mine = open(states).read().splitlines()
            pc, mar, a, carry, step = woke.split()
            assert (pc, int(step)) == ('000', FETCH), woke
            theirs = compare.model_states(rom or 'b8script', ram, typed, count, (int(mar, 16), int(a, 16), int(carry)))
            for i, (x, y) in enumerate(zip(mine, theirs)):
                if x != y:
                    raise SystemExit(f'{name}, step {i + 1}: the board says {x}, and the model {y} (PC MAR A carry step)')
            assert len(mine) == len(theirs) == count, (len(mine), len(theirs), count)
            done[name] += count
    for name, count in done.items():
        print(f'{name}: the board and tools/model.c are the same at every one of {count:,} steps')


if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    pair = lambda text: tuple(text.split(','))
    ap.add_argument('--bank', type=int, default=28)
    ap.add_argument('--no', type=pair, default=())
    ap.add_argument('--only', type=pair)
    ap.add_argument('--stuck', action='append', default=[], type=lambda t: (t.split(':')[0], int(t.split(':')[1])))
    ap.add_argument('--cut', action='append', default=[])
    ap.add_argument('--join', action='append', default=[], type=pair)
    ap.add_argument('--swap', action='append', default=[], type=pair)
    ap.add_argument('--keys', default='')
    ap.add_argument('--float', default='k', choices=['0', '1', 'k', 'r'])
    ap.add_argument('--fight', default='0', choices=['0', '1'])
    ap.add_argument('--steps', type=int, default=60_000_000)
    ap.add_argument('--flash', default=FLASH)
    ap.add_argument('--guest')
    ap.add_argument('--prove', action='store_true')
    args = ap.parse_args()
    if args.prove:
        sys.exit(prove())
    gone = [r for r in REFS if args.only and r not in args.only or r in args.no]
    more = dict(bank=args.bank, float=args.float, fight=args.fight)
    if args.bank > 28:
        more['count'] = 1 << 18
    else:
        more.update(steps=args.steps, quiet=4_000_000, dead=20_000_000)
    if args.guest:
        more['guest'] = args.guest
    if args.keys:
        more['keys'] = args.keys.encode().decode('unicode_escape').encode('latin1').hex()
    result = Bench(args.flash).ask(words(args.stuck, args.cut, args.join, args.swap, gone, **more))
    if args.bank > 28:
        for name in [f'PC{i}' for i in range(14)] + [f'A{i}' for i in range(16)] + [f'D{i}' for i in range(8)] + [f'S{i}' for i in range(6)] + ['ROM_OE', 'RD', 'WR', 'A_OE', 'A_LD', 'PC_LD', 'MARL_LD', 'MARH_LD', 'MAR_CNT', 'F0', 'F1', 'F2', 'PCC', 'P0', 'P1', 'P2', 'P3', 'P4', 'P5', 'CARRY', 'H5X', 'IO', 'CLKD']:
            rises, level = result['rises'][NUMBER[name]], result['levels'][NUMBER[name]]
            print(f'{name:7}', f'{rises / (1 << 18) * 7372800:12,.1f} Hz' if level == 2 else f'    stays {level}')
    else:
        print(result['said'].replace('\r', ''))
        print({k: v for k, v in result.items() if k != 'said'}, f'PC ${result["low"]:04X} to ${result["high"]:04X}')
