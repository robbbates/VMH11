#!/usr/bin/env python3
"""What the Smalltalk's ROM and its card need from tools/ref_smalltalk.py.

    python3 tools/build_smalltalk.py rom             banks/languages/smalltalk/codes.asm: the numbers that the ROM and the library agree on
    python3 tools/build_smalltalk.py                 that, and banks/languages/smalltalk/LIBRARY.IM: the library as it lies in RAM

LIBRARY.IM goes on the card, into the folder ST:  python3 tools/card.py add CARD.IMG ST/ banks/languages/smalltalk/LIBRARY.IM
The ROM reads it at power-on. Change a method in LIBRARY.ST, and only the image has to be made again. Change a code, a message that the ROM knows or
the first classes, and the ROM too: a byte in the image, VERSION, says whether the two fit each other."""
import os
import sys

import places
import ref_smalltalk as st

FOLDER = places.folder('smalltalk')


def names():
    """[(name, number, what it is)] for the source"""
    im = st.library()
    out = [('; ---- pages of RAM', None)]
    out += [(n, getattr(st, n) << 8) for n in ('STKL', 'STKH', 'KIND', 'GLOL', 'GLOH', 'SUPER', 'CSEL', 'CPAG', 'CMETL', 'CMETP', 'SCR', 'CHARS', 'SELS', 'NAMES', 'VARS', 'ERRS')]
    out += [('SHORTS', st.SHORTS), ('START', st.START), ('LINE', st.LINE), ('END', st.END)]
    out += [('; ---- page 0', None)] + [(n, getattr(st, n)) for n in ('TRUE', 'FALSE', 'VERSION', 'FREE', 'NSEL', 'NGLO', 'BASE', 'BACK', 'MANY', 'KEYED', 'ERU', 'METHOD', 'TEXTPOS')]
    out += [('VERSNO', st.version()), ('DEEP', st.DEEP), ('STAYS', st.STAYS), ('LONGEST', st.LONGEST), ('LINEBLOCK', st.LINEBLOCK), ('SLICE', st.SLICE), ('STARTSEC', st.START >> 9)]
    out += [('; ---- the codes', None)] + [('O_' + n.replace(':', '_').replace('-', 'M'), i) for i, n in enumerate(st.CODES) if n]
    out += [('O_ROW', st.GROUP), ('PRIM', st.PRIMS)]
    out += [('; ---- the first messages', None)] + [('S_' + n, i + 1) for i, n in enumerate(st.SPECNAMES)]
    out += [('S_' + n.replace(':', '').upper(), st.MESSAGES.index(n) + 1) for n in st.INLINE + st.KNOWN]
    out += [('; ---- classes', None)] + [('C_' + n.upper(), im.globals[n]) for n in ('Integer', 'Array', 'String', 'Symbol', 'ByteArray', 'Block', 'Env', 'UndefinedObject')]
    out += [('G_TRAP', im.globals['Trap']), ('G_PROCESSOR', im.globals['Processor'])]
    out += [('; ---- errors', None)] + [('E_' + n, i) for n, i in st.errorplaces().items()]
    at, entries = 0, [('; ---- the names that the compiler always knows: where in the page VARS', None)]
    for name, *_ in st.ENTRIES:
        entries.append(('V_' + {'^': 'WAY'}.get(name, name.upper()), at)); at += 4 + len(name)
    return out + entries + [('V_END', at)], im


def main():
    lines, im = names()
    text = '; Made by tools/build_smalltalk.py out of tools/ref_smalltalk.py. The numbers that the ROM and the library in LIBRARY.IM agree on\n'
    for name, n in lines:
        text += name + '\n' if n is None else '%-16s= $%0*X\n' % (name, 4 if n > 255 else 2, n)
    path = os.path.join(FOLDER, 'codes.asm')
    if not os.path.exists(path) or open(path).read() != text:
        open(path, 'w').write(text)
    if sys.argv[1:] != ['rom']:
        data = im.file()
        open(os.path.join(FOLDER, 'LIBRARY.IM'), 'wb').write(data)
        print('LIBRARY.IM: %d bytes, and %d are free' % (len(data), st.END - im.free))


if __name__ == '__main__':
    main()
