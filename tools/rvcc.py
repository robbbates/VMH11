#!/usr/bin/env python3
"""A C compiler for VMH11's RISC-V, ROM bank 12. It runs on a PC, and what it makes runs there or here:

    python rvcc.py GAME.C                   makes GAME.RV: that goes into the folder C of the card
    python rvcc.py GAME.C --run             makes it, and runs it on this PC, where every address is checked
    python rvcc.py GAME.RV --run            runs one that is made already

    python rvcc.py MAIN.C DRAW.C            several files are one program, MAIN.RV
    -o NAME.RV                              another name
    -Os                                     a shorter program, and a slower one. Without it: -O2
    -DNAME=3  -Iinclude                     the same as with every C compiler
    --run ONE TWO                           what stands behind --run goes to the program, as if it had been typed behind its name in VMH11's list
    --gcc                                   with GCC and not with zig, if both are there
    --floats                                printf knows %f. It is found in the sources by itself, so this is only for a % that is put together when the program runs

What the PC needs, once:    pip install ziglang unicorn pyelftools
    ziglang is the compiler, clang among other things. Or GCC, as riscv64-unknown-elf-gcc or riscv-none-elf-gcc.
    unicorn is only for --run: it is a RISC-V, and others.  pyelftools is only for --run too, and says which line of the source it was.

docs/riscv.md has the rest: which functions there are, and what a program should know about VMH11. The C library is banks/computers/riscv/c.
"""
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import time

LIBRARY = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'banks', 'computers', 'riscv', 'c'))
CODE0 = 0x0100                  # these three are in banks/computers/riscv/riscv.asm and list.asm too
STACK0 = 0xF8C0
MEMORY_END = 0xF900             # (between the two: what was typed for the program)
CLOCK = 7_372_800               # steps a second on VMH11,
STEPS = {'mul': 500, 'mulh': 1000, 'div': 2000}      # and how many an instruction takes, about: these depend on the numbers,
REST = 65                       # and this is the mean of all others, in four programs


def stop(text):
    sys.exit('rvcc: ' + text)


# ============================================================
#  From C to .RV
# ============================================================
GCCS = ['riscv64-unknown-elf-gcc', 'riscv-none-elf-gcc', 'riscv32-unknown-elf-gcc']


def compiler(want_gcc):
    """The start of a command, for the compiler that is there."""
    gcc = next((g for g in GCCS if shutil.which(g)), None)
    if not want_gcc:
        try:
            import ziglang                                                      # noqa: F401
            return [sys.executable, '-m', 'ziglang', 'cc', '-target', 'riscv32-freestanding-none', '-mcpu=generic_rv32+m', '-fno-sanitize=all'], []
        except ImportError:
            pass
    if gcc:
        return [gcc, '-march=rv32im', '-mabi=ilp32', '-nostdlib', '-nostartfiles', '-ffreestanding', '-fbuiltin', '-Wl,--no-warn-rwx-segments'], ['-lgcc']
    stop('there is no ' + ('GCC for RISC-V' if want_gcc else 'compiler') + ' here. This brings one, and what --run needs:\n\n    pip install ziglang unicorn pyelftools')


def has_floats(sources):
    """Is there a %f, %e or %g in a text of theirs, or in the headers that they bring themselves? Then printf and scanf get what they need for it."""
    todo, seen = list(sources), set()
    while todo:
        name = os.path.abspath(todo.pop())
        if name in seen or not os.path.exists(name):
            continue
        seen.add(name)
        text = open(name, encoding='latin-1').read()
        if any(re.search(r'%[-+ #0]*[\d*]*(\.[\d*]*)?[lL]?[efgEFG]', s) for s in re.findall(r'"(?:\\.|[^"\\\n])*"', text)):
            return True
        todo += [os.path.join(os.path.dirname(name), h) for h in re.findall(r'^\s*#\s*include\s*"([^"]+)"', text, re.M)]
    return False


def symbols(elf):
    """The names in a 32-bit ELF file, as {name: (address, size, is it a function)}, and its pieces as {name: (address, bytes, has it bytes in the file)}."""
    shoff, = struct.unpack_from('<I', elf, 32)
    size, count, names = struct.unpack_from('<HHH', elf, 46)
    heads = [struct.unpack_from('<10I', elf, shoff + i * size) for i in range(count)]
    text = lambda at: elf[at:elf.index(b'\0', at)].decode('latin-1')
    pieces = {text(heads[names][4] + h[0]): (h[3], elf[h[4]:h[4] + h[5]] if h[1] != 8 else b'', h[5]) for h in heads}
    found = {}
    for h in heads:
        if h[1] == 2:                                                           # the table of names
            for at in range(h[4], h[4] + h[5], 16):
                name, value, length, info = struct.unpack_from('<IIIB', elf, at)
                found[text(heads[h[6]][4] + name)] = (value, length, info & 15 == 2)
    return found, pieces


def build(sources, options, gcc=False, floats=False):
    """The bytes of a .RV, and the ELF file that it was made from."""
    for s in sources:
        if not os.path.exists(s):
            stop(f'there is no {s}')
    start, end = compiler(gcc)
    if floats or has_floats(sources):
        options = options + ['-DFLOATS']
    if not any(o.startswith('-O') for o in options):
        options = ['-O2'] + options
    library = [os.path.join(LIBRARY, n) for n in sorted(os.listdir(LIBRARY)) if n.endswith('.c')]
    with tempfile.TemporaryDirectory() as folder:
        out = os.path.join(folder, 'a.elf')
        # Each function and each variable is a piece of its own, and the linker leaves out every piece that nobody asks for (--gc-sections)
        command = start + ['-g', '-Wall', '-fno-stack-protector', '-ffunction-sections', '-fdata-sections', '-fno-common', '-isystem', os.path.join(LIBRARY, 'include'),
                           *options, '-Wl,-T,' + os.path.join(LIBRARY, 'link.ld'), '-Wl,--gc-sections', '-o', out,
                           '-x', 'c', *sources, *library, *(['-x', 'none'] if end else []), *end]
        if subprocess.run(command).returncode or not os.path.exists(out):
            sys.exit(1)
        elf = open(out, 'rb').read()
    names, pieces = symbols(elf)
    code, data, zero = pieces['.text'][1], pieces.get('.data', (0, b'', 0))[1], names['_end'][0] - names['_data_end'][0]
    data = data.ljust(names['_data_end'][0] - CODE0 - len(code), b'\0')         # (if the linker left a gap)
    if names['_end'][0] >= STACK0 & 0xFF00:
        stop(f'too big: {len(code):,} bytes of code, {len(data):,} of data and {zero:,} that start at 0 are {len(code) + len(data) + zero:,}. '
             f'There is room for {(STACK0 & 0xFF00) - CODE0:,}, and the stack wants some of it')
    head = b'RV' + struct.pack('<HHHH', names['_start'][0], len(code), len(data), zero)
    return head.ljust(16, b'\0') + code + data, elf


def sizes(rv):
    """Where it starts, and how long its code, its data and its zeroed part are."""
    if rv[:2] != b'RV' or len(rv) < 16:
        stop('that is no .RV')
    start, code, data, zero = struct.unpack_from('<HHHH', rv, 2)
    if len(rv) < 16 + code + data:
        stop('that .RV is not complete')
    return start, code, data, zero


# ============================================================
#  Running one on the PC: a RISC-V, the services of banks/computers/riscv/system.asm, and somebody who looks at each address
# ============================================================
class Wrong(Exception):
    """The program did what it should not."""


class Ended(Exception):
    """The program is over: exit."""


class Keys:
    """The keyboard of the PC, one key at a time, as VMH11's terminal sends them. Also if it is no keyboard, but a file or what another program says."""
    def __enter__(self):
        self.row = []                                                           # an arrow is three characters
        self.real = sys.stdin.isatty()
        self.windows = os.name == 'nt'
        if self.real and self.windows:
            import msvcrt
            self.ms = msvcrt
            os.system('')                                                       # (this makes the screen of Windows understand ESC [ ...)
        elif self.real:
            import termios
            import tty
            self.before = termios.tcgetattr(0)
            tty.setcbreak(0)                                                    # no waiting for Enter, no echo. Ctrl-C stays what it is
        return self

    def __exit__(self, *_):
        if self.real and not self.windows:
            import termios
            termios.tcsetattr(0, termios.TCSADRAIN, self.before)

    def waits(self):
        if self.row:
            return True
        if self.real and self.windows:
            return self.ms.kbhit()
        if self.windows:
            return True
        import select
        return bool(select.select([0], [], [], 0)[0])

    def get(self):
        if self.row:
            return self.row.pop(0)
        if self.real and self.windows:
            c = self.ms.getwch()
            if c in '\0\xe0':                                                   # an arrow, in the PC's own way
                self.row = list(b'\x1b[' + {'H': b'A', 'P': b'B', 'M': b'C', 'K': b'D'}.get(self.ms.getwch(), b''))
                return self.get() if len(self.row) == 3 else self.nothing()
            if c == '\x03':
                raise KeyboardInterrupt
            return ord(c) & 255
        c = os.read(0, 1)
        if not c:
            raise Wrong('it waits for a key, and there is no more input')
        return 13 if c == b'\n' else c[0]

    def nothing(self):
        self.row = []
        return self.get()


class Machine:
    def __init__(self, rv, typed='', elf=None):
        try:
            import unicorn
            from unicorn import riscv_const as r
        except ImportError:
            stop('--run needs Unicorn, a RISC-V for the PC:\n\n    pip install unicorn pyelftools')
        self.u, self.r = unicorn, r
        start, code, data, zero = sizes(rv)
        self.start, self.code1 = start, CODE0 + code
        self.brk = self.code1 + data + zero
        self.cpu = cpu = unicorn.Uc(unicorn.UC_ARCH_RISCV, unicorn.UC_MODE_RISCV32)
        cpu.mem_map(0, 0x10000)
        cpu.mem_write(CODE0, rv[16:16 + code + data])
        typed = typed.encode('latin-1')[:63]
        cpu.mem_write(STACK0, typed + b'\0')
        cpu.reg_write(r.UC_RISCV_REG_X2, STACK0)
        cpu.reg_write(r.UC_RISCV_REG_X10, STACK0)
        self.count, self.steps, self.wrong, self.code = 0, 0, None, None
        self.costs = {}                                                         # how many steps a block takes, by its address
        self.lowest = STACK0                                                    # how far down the stack has been
        self.files, self.line, self.folder = {}, b'', []
        self.out = sys.stdout.buffer
        cpu.hook_add(unicorn.UC_HOOK_MEM_READ | unicorn.UC_HOOK_MEM_WRITE, self.looked)
        cpu.hook_add(unicorn.UC_HOOK_MEM_INVALID, self.looked)
        cpu.hook_add(unicorn.UC_HOOK_BLOCK, self.jumped)
        cpu.hook_add(unicorn.UC_HOOK_INTR, self.asked)
        self.elf = elf
        self.names = [(a, n, name.split('.')[0]) for name, (a, n, f) in symbols(elf)[0].items() if f and a >= CODE0] if elf else []
        self.begins = {a for a, _, _ in self.names}
        self.last = None                                                        # the last instruction of the block before
        self.calls = []                                                         # who called whom, the newest last: (where it goes on afterwards, the stack pointer, where the call stands)
        self.table = None                                                       # the lines of the source, by address: lines() fills it

    # ---- every load and every store comes by here
    def looked(self, cpu, kind, at, size, value, _):
        write = kind in (self.u.UC_MEM_WRITE, self.u.UC_MEM_WRITE_UNMAPPED)
        bad = self.judge(at, size, write)
        if bad:
            self.fail(f'it {"writes" if write else "reads"} {size} byte{"s" * (size > 1)} {"to" if write else "from"} ${at & 0xFFFFFFFF:04X}: {bad}')
            return False
        return True

    def judge(self, at, size, write):
        """What is wrong with this address? None, if it is the program's."""
        at &= 0xFFFFFFFF
        end = at + size
        if self.code1 <= at and end <= self.brk:
            return None
        if at < CODE0:
            return 'a null pointer' if at == 0 else 'a null pointer, or near one. Nothing of a program is below $0100'
        if at < self.code1:
            return "that is the program's code" + ('' if write else ', and the ROM rewrites it, so nothing can be read there')
        if end > MEMORY_END:
            return f"outside the program's memory, which ends at ${MEMORY_END:04X}"
        sp = self.cpu.reg_read(self.r.UC_RISCV_REG_X2)
        if at < sp:
            return f"nobody's memory. What the program has asked for ends at ${self.brk:04X}, and its stack begins at ${sp:04X}"
        return None

    # ---- and every jump: a block is what runs from one jump to the next
    def jumped(self, cpu, at, size, _):
        if not CODE0 <= at < self.code1 or at & 3:
            self.fail(f'it jumps to ${at & 0xFFFFFFFF:04X}, where no code is', self.last)
            return
        self.count += size >> 2
        if at not in self.costs:
            words = struct.unpack(f'<{size >> 2}I', cpu.mem_read(at, size))
            kinds = ['' if w & 0xFE00007F != 0x02000033 else 'div' if w >> 14 & 1 else 'mulh' if w >> 12 & 3 else 'mul' for w in words]
            self.costs[at] = sum(STEPS.get(k, REST) for k in kinds)
        self.steps += self.costs[at]
        sp = cpu.reg_read(self.r.UC_RISCV_REG_X2)
        if self.begins:
            self.called(at, sp, cpu.reg_read(self.r.UC_RISCV_REG_X1))
        self.last = at + size - 4
        if sp < self.lowest:
            self.lowest = sp
            if sp < self.brk:
                self.fail(f"the stack is full: it has come down to ${sp:04X}, and what the program uses goes up to ${self.brk:04X}")

    def fail(self, text, at=None):
        if not self.wrong:
            self.wrong = (self.cpu.reg_read(self.r.UC_RISCV_REG_PC) if at is None else at, text)
        self.cpu.emu_stop()

    def called(self, at, sp, ra):
        """Keep self.calls right. A call leaves the address behind itself in ra, and a return goes there, with the stack as it was.
        A function that ends with a call of another only jumps to it, and that one returns for both: it is written down with the same way back."""
        calls = self.calls
        while calls and calls[-1][0] == at and calls[-1][1] == sp:
            calls.pop()                                                         # returned
        if self.last is None or at not in self.begins:
            return
        if ra == self.last + 4:
            calls.append((ra, sp, self.last))
        elif calls and self.function(at) != self.function(self.last):
            back, n = calls[-1][0], len(calls)
            while n and calls[n - 1][0] == back:                                # (two that jump to each other for ever should not fill the PC's memory)
                n -= 1
                if calls[n][2] == self.last:
                    del calls[n:]
            calls.append((back, sp, self.last))

    def function(self, pc):
        return next((name for a, n, name in self.names if a <= pc < a + n), '')

    def where(self, pc):
        """$0234, in draw (GAME.C, line 12)"""
        name, line = self.function(pc), self.source(pc)
        return f'${pc:04X}' + (f', in {name}' if name else '') + (f' ({line})' if line else '')

    def whose(self, pc):
        """If the mistake is in the library: which of its functions did the program call, and where? Otherwise nothing."""
        if not self.elf or self.ours(pc):
            return ''
        name = self.function(pc)
        for _, _, call in reversed(self.calls):
            if self.ours(call):
                line = self.source(call)
                return f'    {self.function(call)} called {name}' + (f' ({line})' if line else '') + '\n'
            name = self.function(call)
        return ''

    def lines(self):
        """Which piece of code came from which line: [(from, to, file, line, is it the program's own, and not the library's)]"""
        if self.table is not None:
            return self.table
        self.table = []
        try:
            import io
            from elftools.elf.elffile import ELFFile
        except ImportError:
            return self.table
        library = os.path.normcase(LIBRARY + os.sep)
        dwarf = ELFFile(io.BytesIO(self.elf)).get_dwarf_info()
        for unit in dwarf.iter_CUs():
            program = dwarf.line_program_for_CU(unit)
            if not program:
                continue
            path = os.path.normcase(os.path.normpath(unit.get_top_DIE().get_full_path()))
            own = not path.startswith(library) and not re.search('compiler_rt|libgcc', path)      # (those two are what the compilers bring themselves)
            files, old, piece = program['file_entry'], program['version'] < 5, []
            for entry in program.get_entries():
                if entry.state is None:
                    continue
                piece.append(entry.state)
                if entry.state.end_sequence:
                    # A function that nobody calls was left out by the linker, but its lines are still listed, as if it were at address 0. Nothing that is there begins below CODE0
                    if piece[0].address >= CODE0:
                        self.table += [(a.address, b.address, files[a.file - old].name.decode(errors='replace').replace('\\', '/').split('/')[-1], a.line, own)
                                       for a, b in zip(piece, piece[1:]) if a.address < b.address]
                    piece = []
        return self.table

    def source(self, pc):
        """GAME.C, line 12"""
        for a, b, file, line, _ in self.lines() if self.elf else []:
            if a <= pc < b:
                return f'{file}, line {line}' if line else file                 # (line 0: the compiler made one piece of several)
        return ''

    def ours(self, pc):
        return any(own for a, b, _, _, own in self.lines() if a <= pc < b)

    # ---- the services. The numbers and what they do: banks/computers/riscv/system.asm
    def asked(self, cpu, number, _):
        r, pc = self.r, cpu.reg_read(self.r.UC_RISCV_REG_PC) - 4               # (Unicorn is at the next one already)
        if number != 8:
            self.fail('no such instruction', pc)
            return
        a0, a1, a2, a7 = (cpu.reg_read(n) for n in (r.UC_RISCV_REG_X10, r.UC_RISCV_REG_X11, r.UC_RISCV_REG_X12, r.UC_RISCV_REG_X17))
        try:
            answer = self.service(a7, a0, a1 & 0xFFFF, a2, a1 - (a1 >> 31 << 32))
        except Wrong as w:
            self.fail(str(w), pc)
            return
        except Ended:
            cpu.emu_stop()
            return
        if answer is not None:
            cpu.reg_write(r.UC_RISCV_REG_X10, answer & 0xFFFFFFFF)

    def room(self, at, n, write, what):
        """May a service use these bytes of the program's?"""
        bad = n and self.judge(at, n, write)
        if bad:
            raise Wrong(f'it asks to {what} {n:,} bytes {"to" if write else "from"} ${at:04X}: {bad}')

    def text(self, at):
        out = b''
        while True:
            self.room(at + len(out), 1, False, 'take a name')
            c = bytes(self.cpu.mem_read(at + len(out), 1))
            if c == b'\0':
                return out.decode('latin-1')
            out += c

    def service(self, number, a0, a1, a2, a1signed):
        cpu = self.cpu
        if number == 64:                                                        # write
            a2 &= 0xFFFF
            self.room(a1, a2, False, 'write')
            what = bytes(cpu.mem_read(a1, a2))
            if a0 < 3:
                self.out.write(what.replace(b'\n', b'\r\n') if self.keys.windows else what)
                self.out.flush()
                return a2
            if a0 not in self.files:
                return -9
            f = self.files[a0]
            return f.write(what[:0x20000 - f.tell()])
        if number == 63:                                                        # read
            a2 &= 0xFFFF
            self.room(a1, a2, True, 'read')
            if a0 == 0:
                if not self.line:
                    self.line = self.typed()
                what, self.line = self.line[:a2], self.line[a2:]
            elif a0 in self.files:
                what = self.files[a0].read(a2)
            else:
                return -9
            cpu.mem_write(a1, what)
            return len(what)
        if number == 249:                                                       # copy, the first byte first
            a0 &= 0xFFFF
            a2 &= 0xFFFF
            self.room(a1, a2, False, 'copy') if not a0 == a1 + 1 else self.room(a1, 1, False, 'copy')
            self.room(a0, a2, True, 'copy')
            what = bytes(cpu.mem_read(a1, a2))
            near = a0 - a1
            if 0 < near < a2:                                                   # what it has just written is what it reads next
                what = (what[:near] * (a2 // near + 1))[:a2]
            cpu.mem_write(a0, what)
            return None
        if number == 244:
            return self.keys.get()
        if number == 245:
            return int(self.keys.waits())
        if number == 247:
            time.sleep((a0 & 0xFFFF) / 1000)
            return 0
        if number == 93:
            self.code = a0 - (a0 >> 31 << 32)
            raise Ended
        if number == 214:                                                       # brk
            if a0 & 0xFFFF and a0 >> 8 & 0xFF < STACK0 >> 8:
                self.brk = a0 & 0xFFFF
            return self.brk
        if number == 248:
            return time.time_ns() // 1000 & 0xFFFF
        if number in (56, 35):                                                  # open, delete
            name = self.text(a1)
            if len(name) > 12:
                return -36
            there = self.find(name)
            if number == 35:
                if not there:
                    return -2
                os.remove(there)
                return 0
            free = next((n for n in range(3, 9) if n not in self.files), None)
            if not free:
                return -24
            if not there and not a2 & 0x40 or re.search(r'[/\\:]', name) or not name:
                return -2
            f = open(there or name.upper(), 'w+b' if not there or a2 & 0x200 else 'r+b' if a2 & 3 else 'rb', buffering=0)
            if a2 & 0x400:
                f.seek(0, 2)
            self.files[free] = f
            return free
        if number == 57:
            if a0 not in self.files:
                return -9
            self.files.pop(a0).close()
            return 0
        if number == 62:
            if a0 not in self.files:
                return -9
            f, here = self.files[a0], self.files[a0].tell()
            end = f.seek(0, 2)
            to = a1signed + {0: 0, 1: here}.get(a2, end)
            f.seek(to if 0 <= to <= end else here)
            return to if 0 <= to <= end else -22
        if number == 246:
            self.room(a1, 16, True, 'list a file')
            n = a0 & 255
            if n == 1:
                self.folder = sorted(f for f in os.listdir('.') if len(f) <= 12 and os.path.isfile(f))[:255]
            if not 0 < n <= len(self.folder):
                cpu.mem_write(a1, bytes(16))
                return 0
            f = self.folder[n - 1]
            cpu.mem_write(a1, f.encode('latin-1', 'replace').ljust(13, b'\0') + os.path.getsize(f).to_bytes(4, 'little')[:3])
            return 1
        return -38

    @staticmethod
    def find(name):
        """A file of this folder. The card does not mind small letters and capitals, and a PC may."""
        return next((f for f in sorted(os.listdir('.'), key=lambda f: f != name) if f.upper() == name.upper() and os.path.isfile(f)), None)

    def typed(self):
        """A line, as the ROM takes one."""
        row = bytearray()

        def show(b):
            if self.keys.real:
                self.out.write(b)
                self.out.flush()
        while True:
            try:
                c = self.keys.get()
            except Wrong:                                                       # (a file that ends: the end of all input)
                return bytes(row)
            if c == 13:
                show(b'\r\n')
                return bytes(row) + b'\n'
            if c in (8, 127) and row:
                row.pop()
                show(b'\b \b')
            elif c in (4, 26) and not row:
                return b''
            elif 32 <= c != 127 and len(row) < 126:
                row.append(c)
                show(bytes([c]))

    def run(self):
        """Run it to its end. Gives the program's own code, or 1 if something went wrong."""
        r, before = self.r, time.time()
        with Keys() as self.keys:
            try:
                self.cpu.emu_start(self.start, 0xFFFFFFFC)
            except self.u.UcError as e:
                if not self.wrong:
                    self.wrong = (self.cpu.reg_read(r.UC_RISCV_REG_PC), 'no such instruction' if e.errno in (self.u.UC_ERR_INSN_INVALID, self.u.UC_ERR_EXCEPTION) else str(e))
            except KeyboardInterrupt:
                self.wrong = (self.cpu.reg_read(r.UC_RISCV_REG_PC), 'stopped with Ctrl-C')
        for f in self.files.values():
            f.close()
        self.seconds = time.time() - before
        return 1 if self.wrong else self.code

    def report(self):
        if self.wrong:
            pc, text = self.wrong
            print(f'\nAt {self.where(pc)}:\n    {text}\n{self.whose(pc)}', end='', file=sys.stderr)
        else:
            print(f'\nIt ended with {self.code}', file=sys.stderr)
        print(f'{self.count:,} instructions: some {self.steps / CLOCK:,.1f} seconds on VMH11, and the time for the card, the screen and the keys. '
              f'The stack took {STACK0 - self.lowest:,} bytes', file=sys.stderr)


def main(words):
    if not words or words[0] in ('-h', '--help'):
        print(__doc__)
        return 0
    run, typed = '--run' in words, []
    if run:
        typed = words[words.index('--run') + 1:]
        words = words[:words.index('--run')]
    gcc, floats, out, files, options = False, False, None, [], []
    while words:
        w = words.pop(0)
        if w == '-o':
            out = words.pop(0) if words else stop('-o wants a name')
        elif w in ('-D', '-I', '-U'):
            options += [w + (words.pop(0) if words else '')]
        elif w == '--gcc':
            gcc = True
        elif w == '--floats':
            floats = True
        elif w.startswith('-'):
            options.append(w)
        else:
            files.append(w)
    if not files:
        stop('which file?')
    elf = None
    if files[0].upper().endswith('.RV'):
        if not run:
            stop('a .RV is made already. With --run behind it, it runs here')
        name = files[0]
        rv = open(name, 'rb').read()
    else:
        rv, elf = build(files, options, gcc, floats)
        folder, first = os.path.split(files[0])
        name = out or os.path.join(folder, os.path.splitext(first)[0].upper() + '.RV')
        with open(name, 'wb') as f:
            f.write(rv)
        _, code, data, zero = sizes(rv)
        print(f'{name}: {len(rv):,} bytes. {code:,} of code, {data:,} of data, and {zero:,} more that start at 0. '
              f'That leaves {STACK0 - CODE0 - code - data - zero:,} for malloc and the stack')
        if len(os.path.basename(name)) > 12:
            print(f"That name is too long for VMH11's card: 8 letters and .RV. Use -o")
    if not run:
        return 0
    machine = Machine(rv, ' '.join([os.path.splitext(os.path.basename(name))[0]] + typed), elf)
    code = machine.run()
    machine.report()
    return code & 255


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
