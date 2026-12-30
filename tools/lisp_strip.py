#!/usr/bin/env python3
"""Take the comments and the spare spaces out of a Lisp text.

    python3 tools/lisp_strip.py banks/languages/lisp/PRELUDE.LSP banks/languages/lisp/PRELUDE.MIN

The ROM holds its library as text, a byte a character, so what a reader does not need is left
out: a comment, from ; to the end of its line, a line end, and a space that parts nothing.
A space is kept only between two things that would run together without it. What is inside
a string stays as it is.

tools/build_roms.sh does this before it assembles lisp.asm, which takes in the .MIN.
"""
import sys


def strip(text):
    out, i, gap = [], 0, False
    while i < len(text):
        c = text[i]
        if c == ';':                                    # a comment
            while i < len(text) and text[i] != '\n':
                i += 1
            gap = True
        elif c == '"':                                  # a string, whole
            end = text.index('"', i + 1)
            if gap and out and out[-1] not in '(\'':
                out.append(' ')
            out.append(text[i:end + 1])
            i, gap = end + 1, False
        elif c <= ' ':
            i += 1
            gap = True
        else:
            if gap and out and out[-1][-1] not in '(\'' and c != ')' and c != '(' and out[-1][-1] != ')':
                out.append(' ')
            out.append(c)
            i, gap = i + 1, False
    return ''.join(out)


if __name__ == '__main__':
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    text = strip(open(sys.argv[1], encoding='ascii').read())
    with open(sys.argv[2], 'w', encoding='ascii', newline='') as f:
        f.write(text)
    print(f'{sys.argv[2]}: {len(text)} characters')
