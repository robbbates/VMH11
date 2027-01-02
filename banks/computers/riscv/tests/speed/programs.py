"""Four programs of other people, compiled for VMH11's memory: code from $0100, then the constants and data, then what is 0 at the start, and the stack
down from $FB00. tools/test_riscv.py runs them in ROM bank 20.

    build(FOLDER, NAME, CPU, OUT)   writes OUT, the memory from address 0, and gives {'entry', 'code0', 'code1', 'size', 'bss'}
FOLDER has clones of rswier/c4, nayuki/QR-Code-generator, kokke/tiny-AES-c and madler/zlib. It needs: pip install ziglang pyelftools"""
import os
import subprocess
import sys
import tempfile
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
TOP = 0xFB00
#   name: (ours, theirs, options, the right answer, its instructions with M)
PROGRAMS = {
    'a QR code': (['t_qr.c'], ['QR-Code-generator/c/qrcodegen.c'], ['-DONE'], 29, 138071),
    'AES, 1K': (['t_aes.c'], ['tiny-AES-c/aes.c'], [], 103, 216328),
    'unpack 16K': (['t_puff.c'], ['zlib/contrib/puff/puff.c'], [], 16384, 1091743),
    'C4, fib(15)': (['t_c4.c'], [], [], 610, 537590)}
START = 'int main();__attribute__((section(".start"),naked)) void _start(){__asm__ volatile("call main\\n li a7,93\\n ecall");}'
# Constants lie apart from code, for the code in memory is not the code that the compiler made
SCRIPT = '''ENTRY(_start)
SECTIONS {
  . = 0x100;
  .text : { *(.start) *(.text .text.*) }
  _etext = .;
  .rodata : { *(.rodata .rodata.* .srodata .srodata.*) }
  .data : { *(.data .data.* .sdata .sdata.*) }
  _edata = .;
  .bss : { *(.bss .bss.* .sbss .sbss.* COMMON) }
  _end = .;
  /DISCARD/ : { *(.comment) *(.eh_frame*) *(.note*) *(.riscv.attributes) }
}'''


def build(folder, name, cpu, out):
    import ziglang
    from elftools.elf.elffile import ELFFile
    ours, theirs, options, _, _ = PROGRAMS[name]
    headers = os.path.join(os.path.dirname(ziglang.__file__), 'lib', 'libc', 'include')
    with tempfile.TemporaryDirectory() as tmp:
        path = lambda f: os.path.join(tmp, f)
        open(path('start.c'), 'w').write(START)
        open(path('link.ld'), 'w').write(SCRIPT)
        text = open(os.path.join(HERE, '..', '..', '..', '..', '..', 'docs', 'lisp.md'), 'rb').read()[:16384]
        z = zlib.compressobj(9, 8, -15)
        z = z.compress(text) + z.flush()
        open(path('gz.h'), 'w').write('static const unsigned char gz[]={' + ','.join(map(str, z)) + '};')
        c4 = open(os.path.join(folder, 'c4', 'c4.c')).read()
        open(path('c4_32.c'), 'w').write(c4.replace('#define int long long', '').replace('256*1024', '8*1024'))      # an int of 32 bits, and less memory
        subprocess.run([sys.executable, '-m', 'ziglang', 'cc', '-target', 'riscv32-linux-musl', '-mcpu=' + cpu, '-O2', '-static', '-nostartfiles', '-nostdlib',
                        '-fno-builtin', '-fno-sanitize=all', '-fno-stack-protector', '-fno-pic', '-w', '-Wl,-T,' + path('link.ld'), '-I' + tmp, '-I' + folder,
                        *(x for h in ('riscv32-linux-musl', 'generic-musl', 'any-linux-any') for x in ('-isystem', os.path.join(headers, h))),
                        path('start.c'), os.path.join(HERE, 'lib.c'), *(os.path.join(HERE, f) for f in ours), *(os.path.join(folder, f) for f in theirs),
                        '-o', path('x'), *options], check=True)
        elf = ELFFile(open(path('x'), 'rb'))
        memory, end = bytearray(65536), 0
        for s in elf.iter_sections():
            if s['sh_flags'] & 2:                               # it takes up memory
                end = max(end, s['sh_addr'] + s['sh_size'])
                if s['sh_type'] != 'SHT_NOBITS':
                    memory[s['sh_addr']:s['sh_addr'] + s['sh_size']] = s.data()
        names = {s.name: s['st_value'] for s in elf.get_section_by_name('.symtab').iter_symbols()}
        assert end < TOP, f'{name}: {end} bytes do not fit'
        open(out, 'wb').write(memory[:end])
        return {'entry': elf['e_entry'], 'code0': 0x100, 'code1': names['_etext'] + 3 & ~3, 'size': names['_edata'] - 0x100, 'bss': names['_end'] - names['_edata']}
