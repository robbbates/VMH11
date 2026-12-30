#!/usr/bin/env python3
"""The eight GALs' logic, taken from their .jed fuse files and written as C or as Verilog.

    python3 tools/fuses.py c  > gals.c      for a fast simulator that runs the real fuses
    python3 tools/fuses.py v  > gals.v      one Verilog module, for a logic minimizer or an FPGA
    python3 tools/fuses.py count            how full the GALs are
    python3 tools/fuses.py test             hold the C against tools/sim.py, chip by chip

tools/sim.py reads the same fuses and turns them into Python, about 5,000 steps a second. This
is for when that is too slow. Like sim.py, it knows nothing about what an instruction means:
it is only the fuses and the wires. ROM, RAM and the UART are not in it.

THE C. For each chip, SEQ for one, there are three functions:

    settle_SEQ()        put the chip's outputs on its wires. The signals run from chip to chip,
                        so call all eight, again and again, until no wire changes
    clock_SEQ(next)     work out what its registers will hold after the clock rises. Do this for
                        all eight before any reg[] is changed: they all change at once
    reset_SEQ()         is its reset on? Then all its registers are 0 at once

wire[W_PC0] is what a wire carries, 0 or 1, and reg[SEQ][14] is the register behind pin 14.
A wire has the level that a meter would see: /RD is W_RD, and it is 0 when RAM is read.

TO BREAK THE MACHINE: every pin that is read goes through PIN(chip, pin, wire), and every pin that is
driven through DRIVE(chip, pin, wire, value). Define your own before you include the file. A
leg that makes no contact is a PIN that gives something else for that chip and pin. A wire that
is stuck is a DRIVE that will not change it.
"""
import os
import random
import subprocess
import sys
import tempfile

import gal
import sim

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = [f'D{i}' for i in range(8)]


class Fuses:
    """One chip: for each output pin, its product terms. A term is a list of (pin, level wanted)."""

    def __init__(self, name):
        base = os.path.join(HERE, '..', 'gal', name)
        fuses = sim.read_jedec(base + '.jed')
        _, pins, _ = gal.parse(open(base + '.pld').read())
        self.name = name
        self.wire = {i + 1: sim.WIRES.get(name, {}).get(pin, pin) for i, (pin, _) in enumerate(pins)}
        high = {pin: fuses[5808 + 2 * (23 - pin)] for pin in range(14, 24)}     # is the output the right way up?
        plain = {pin: fuses[5809 + 2 * (23 - pin)] for pin in range(14, 24)}    # no register behind the pin?
        source = {}                             # column of the fuse map -> (pin, is it a register's own, upside down?)
        for pin, column in gal.COLUMN.items():
            source[column] = (pin, pin >= 14 and not plain[pin])

        def term(row):
            """None: never true. []: always true."""
            line = fuses[row * 44:row * 44 + 44]
            if not any(line):
                return None                     # every fuse is connected
            term = []
            for column in range(44):
                if line[column] == 0:
                    pin, register = source[column - column % 2]
                    # an even column is the signal and an odd one its opposite. A register comes back upside down
                    term.append((pin, register, (column % 2 == 0) != register))
            return term

        self.reset = term(0)
        self.outputs = []                       # (pin, registered, right way up, terms, enable)
        for pin in range(14, 24):
            first = gal.FIRST_ROW[pin]
            enable = term(first)
            if enable is None:
                continue                        # this pin is never driven: an input, or not used
            terms = [t for t in (term(row) for row in range(first + 1, first + 1 + gal.TERMS[pin])) if t is not None]
            self.outputs.append((pin, not plain[pin], bool(high[pin]), terms, enable))


def text(terms, signal, no, yes='1', never='0'):
    """Terms as an expression. C and Verilog write & and | alike, and 'no' is how they write NOT."""
    def one(term):
        return ' & '.join(signal(pin, register) if level else no + signal(pin, register) for pin, register, level in term) or yes
    return ' | '.join(f'({one(t)})' for t in terms) or never


# ---------------------------------------------------------------- C
def as_c(chips):
    wires = sorted({w for c in chips for w in c.wire.values()} - {'GND', 'VCC', 'NC'})
    out = ['/* Made by tools/fuses.py from gal/*.jed: the eight GALs. tools/fuses.py says how to use it. */',
           'enum { ' + ', '.join('W_' + w for w in wires) + ', WIRES };',
           'enum { ' + ', '.join(c.name for c in chips) + ', CHIPS };',
           'static const char *const WIRE_NAME[] = { ' + ', '.join(f'"{w}"' for w in wires) + ' };',
           'static const char *const CHIP_NAME[] = { ' + ', '.join(f'"{c.name}"' for c in chips) + ' };',
           'static unsigned char wire[WIRES], reg[CHIPS][24];',
           '#ifndef PIN', '#define PIN(chip, pin, w) wire[w]', '#endif',
           '#ifndef DRIVE', '#define DRIVE(chip, pin, w, value) (wire[w] = (value))', '#endif']
    for c in chips:
        def signal(pin, register):
            return f'reg[{c.name}][{pin}]' if register else f'PIN({c.name}, {pin}, W_{c.wire[pin]})'
        settle, clock = [], []
        for pin, registered, up, terms, enable in sorted(c.outputs, key=lambda o: not o[1]):       # registers first
            if registered:
                clock.append(f'    next[{pin}] = {text(terms, signal, "!")};')
                value = ('' if up else '!') + f'reg[{c.name}][{pin}]'
            else:
                value = ('' if up else '!') + f'({text(terms, signal, "!")})'
            line = f'DRIVE({c.name}, {pin}, W_{c.wire[pin]}, {value});'
            settle.append('    ' + (f'if ({text([enable], signal, "!")}) ' if enable else '') + line)
        out += ['', f'static void settle_{c.name}(void)', '{'] + settle + ['}',
                f'static void clock_{c.name}(unsigned char *next)', '{'] + (clock or ['    (void)next;']) + ['}',
                f'static int reset_{c.name}(void) {{ return {text([c.reset] if c.reset is not None else [], signal, "!")}; }}']
    return '\n'.join(out) + '\n'


# ---------------------------------------------------------------- Verilog
def as_verilog(chips):
    """One module. The data bus is split: din is what ROM, RAM or the UART says, dout is A, and
    a_talks is on while A drives the bus. Every register is clocked by CLK: CLKD is only a copy of it."""
    regs, lines, driven, bus, talks = [], [], [], {}, None
    for c in chips:
        def signal(pin, register):
            return f'{c.name}_{pin}' if register else c.wire[pin]
        reset = text([c.reset], signal, '~', "1'b1") if c.reset is not None else None
        if reset:
            lines.append(f'wire {c.name}_reset = {reset};')
        for pin, registered, up, terms, enable in c.outputs:
            total, name = text(terms, signal, '~', "1'b1", "1'b0"), c.wire[pin]
            if registered:
                r = f'{c.name}_{pin}'
                regs.append(r)
                lines.append(f'always @(posedge CLK or posedge {c.name}_reset) if ({c.name}_reset) {r} <= 0; else {r} <= {total};'
                             if reset else f'always @(posedge CLK) {r} <= {total};')
                total = r
            value = f'{"" if up else "~"}({total})'
            if name in DATA:
                bus[name], talks = value, text([enable], signal, '~')
            else:
                driven.append(name)
                lines.append(f'assign {name} = {value};')
    leave = [n for n in driven if n in ('ROM_OE', 'RD', 'WR', 'IO') or n[0] == 'A' and n[1:].isdigit() or n[:2] == 'PC' and n[2:].isdigit()]
    return '\n'.join(
        ['// Made by tools/fuses.py from gal/*.jed: the eight GALs. ROM_OE, RD and WR are on when 0, and RST resets when 0.',
         'module vmh11_gals(input CLK, input RST, input [7:0] din, output [7:0] dout, output a_talks,',
         '    ' + ', '.join('output ' + n for n in leave) + ');',
         'wire ' + ', '.join(n for n in driven if n not in leave) + ';', 'reg ' + ', '.join(regs) + ';',
         f'assign a_talks = {talks};']
        + [f'assign dout[{i}] = {bus[d]};' for i, d in enumerate(DATA)]
        + [f'wire {d} = a_talks ? dout[{i}] : din[{i}];' for i, d in enumerate(DATA)] + lines + ['endmodule']) + '\n'


def count(chips):
    print('chip   outputs  registers  terms    (of 10, 10 and 120)')
    total = [0, 0, 0]
    for c in chips:
        row = [len(c.outputs), sum(o[1] for o in c.outputs), sum(len(o[3]) for o in c.outputs)]
        total = [a + b for a, b in zip(total, row)]
        print(f'{c.name:<6} {row[0]:7}  {row[1]:9}  {row[2]:5}')
    print(f'all    {total[0]:7}  {total[1]:9}  {total[2]:5}    (of {10 * len(chips)}, {10 * len(chips)} and {120 * len(chips)})')


# ---------------------------------------------------------------- is the C right?
def test(chips, times=3000):
    """Any mixture of levels on a chip's pins must give the same outputs, next registers and reset as tools/sim.py."""
    import ctypes
    with tempfile.TemporaryDirectory() as folder:
        source, library = os.path.join(folder, 'gals.c'), os.path.join(folder, 'gals.so')
        calls = '\n'.join(f'void s_{c.name}(void) {{ for (int i = 0; i < 12; i++) settle_{c.name}(); }}\n'
                          f'void c_{c.name}(unsigned char *n) {{ clock_{c.name}(n); }}\nint r_{c.name}(void) {{ return reset_{c.name}(); }}' for c in chips)
        with open(source, 'w') as f:
            f.write(as_c(chips) + 'unsigned char *wires(void) { return wire; }\nunsigned char *regs(void) { return reg[0]; }\n'
                    'const char *name(int i) { return i < WIRES ? WIRE_NAME[i] : 0; }\n' + calls)
        subprocess.run(['cc', '-O1', '-shared', '-fPIC', '-o', library, source], check=True)
        c_code = ctypes.CDLL(library)
        c_code.name.restype = ctypes.c_char_p
        c_code.wires.restype = c_code.regs.restype = ctypes.POINTER(ctypes.c_ubyte)
        wires, regs, names = c_code.wires(), c_code.regs(), []
        while c_code.name(len(names)):
            names.append(c_code.name(len(names)).decode())
        for number, c in enumerate(chips):
            python = sim.Chip(c.name)
            for _ in range(times):
                net = {w: random.random() < 0.5 for w in names}
                net['NC'] = False
                python.reg = {pin: random.random() < 0.5 for pin in range(14, 24)}
                for i, w in enumerate(names):
                    wires[i] = net[w]
                for pin, value in python.reg.items():
                    regs[number * 24 + pin] = value
                for _ in range(12):
                    python.settle(net, python.reg)
                getattr(c_code, 's_' + c.name)()
                following = (ctypes.c_ubyte * 24)()
                getattr(c_code, 'c_' + c.name)(following)
                want = python.clock(net, python.reg)
                if ([wires[i] for i, w in enumerate(names)] != [net[w] for w in names]
                        or {p: bool(following[p]) for p in want} != want
                        or bool(getattr(c_code, 'r_' + c.name)()) != python.reset(net, python.reg)):
                    raise SystemExit(f'{c.name}: the C and tools/sim.py do not agree')
    print(f'{len(chips)} chips, {times} random mixtures each: the C and tools/sim.py agree')


if __name__ == '__main__':
    every = [Fuses(name) for name in sim.CHIPS]
    what = sys.argv[1] if len(sys.argv) == 2 else ''
    if what == 'c':
        sys.stdout.write(as_c(every))
    elif what == 'v':
        sys.stdout.write(as_verilog(every))
    elif what == 'count':
        count(every)
    elif what == 'test':
        test(every)
    else:
        sys.exit(__doc__)
