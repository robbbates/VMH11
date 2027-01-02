"""Where every ROM is, and the software that goes with it. Every tool asks here, so a folder is named once.

banks/ has a folder for each ROM, on the shelves that the top two toggles choose: languages, computers, games and
the workshop. banks/README.md is the same list, for people.
"""
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
BANKS = os.path.join(ROOT, 'banks')

FOLDERS = {                                             # the ROM's name -> its folder in banks/
    'b8script': 'languages/b8script', 'basic': 'languages/basic', 'lisp': 'languages/lisp',
    'pascal': 'languages/pascal', 'prolog': 'languages/prolog', 'forth': 'languages/forth', 'smalltalk': 'languages/smalltalk',
    'elf': 'computers/elf', 'z80': 'computers/cpm-z80', '6809': 'computers/flex', '6502': 'computers/6502',
    'pdp11': 'computers/pdp11', 'riscv': 'computers/riscv', 'pdp8': 'computers/pdp8', 'zx81': 'computers/zx81',
    'zork': 'games/zork', 'chip8': 'games/chip8', 'chess': 'games/chess', 'reversi': 'games/reversi',
    'files': 'workshop/files', 'edit': 'workshop/editor', 'sheet': 'workshop/sheet', 'calc': 'workshop/calc', 'term': 'workshop/term', 'bench': 'workshop/benchmarks', 'test': 'workshop/test',
    'freerun': 'workshop/test', 'freerun2': 'workshop/test', 'freerun3': 'workshop/test',
    'fbmath': 'languages/basic', 'fbmtest': 'languages/basic',      # BASIC's decimal numbers, and a ROM that tests them
    'sd': 'shared', 'panel': 'shared',      # the card's routines, the panel's,
    'flash': 'shared', 'power': 'shared'}               # and all the ROMs in one file for the flash chip: flash.bin, and power-up.bin for a new board


def folder(name):
    """The folder of a ROM: folder('basic')."""
    return os.path.join(BANKS, *FOLDERS[name].split('/'))


def rom(file):
    """A ROM's source, image or listing: rom('basic.bin'). Another build of one has a dash in its name, 'lisp-stress.bin', and
    stands beside it. A name with a folder in it already is left as it is."""
    if '/' in file or os.sep in file:
        return file
    return os.path.join(folder(file.split('.')[0].split('-')[0]), file)


def programs(name):
    """The example programs that go with a ROM: programs('basic')."""
    return os.path.join(folder(name), 'programs')


# What others wrote, each with a readme that says where it came from
CPM = os.path.join(BANKS, 'computers', 'cpm-disk')      # CP/M itself and its programs
FLEX = os.path.join(folder('6809'), 'software')
APPLE1 = os.path.join(folder('6502'), 'software', 'apple1')        # the four computers of ROM bank 11
KIM1 = os.path.join(folder('6502'), 'software', 'kim1')
PET = os.path.join(folder('6502'), 'software', 'pet')
CPM65 = os.path.join(folder('6502'), 'software', 'cpm65')          # CP/M for the 6502. Its programs are not the Z80's
PDP8 = os.path.join(folder('pdp8'), 'software')
ELF = os.path.join(folder('elf'), 'software')             # Elf/OS, the Studio II's games, and our own programs for the 1802
PSYSTEM = os.path.join(folder('pascal'), 'psystem')
ZORK = os.path.join(folder('zork'), 'stories')
CHIP8 = os.path.join(folder('chip8'), 'software')
ZX81 = os.path.join(folder('zx81'), 'software')
AHL = os.path.join(folder('basic'), 'ahl')               # the games of BASIC Computer Games
