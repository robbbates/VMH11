#!/usr/bin/env python3
"""Make the one-page list of instructions: docs/cheat-sheet.md, and docs/cheat-sheet.html to print.

    python3 tools/cheat_sheet.py            write both
    python3 tools/cheat_sheet.py --pdf      and docs/cheat-sheet.pdf (needs Playwright and Chrome)

The words are here. The bytes and steps come from gal/steps.txt, and so does the check that every
code of the machine is on the sheet, and none that is not.
"""
import html
import os
import sys

import steps

DOCS = os.path.join(steps.HERE, '..', 'docs')
# how it is written; its name in gal/steps.txt, if that is another one; what follows the code (+r: the register's number is added to it. cc: a cell, nn: a
# number); what it does; where MAR is after it ('' = as it was)
SHEET = [
    ('Load A', [
        ('LDA r', '', '+r', 'A = register', 'r + 1'),
        ('LDA cell', 'op cell', ' cc', 'A = cell', 'cell'),
        ('LDA #n', 'op #n', ' nn', 'A = n', ''),
        ('LDA M+', 'op M+', '', 'A = the byte at MAR', '+ 1'),
        ('LMPA', '', '', 'LMP, then LDA M+, in one', 'both new, + 1'),
        ('NXA i', '', '+i', 'pointer i + 1, A = the byte there', 'both new, + 1'),
        ('POP i', '', '+i', 'i - 1, then A = the byte it points to', 'at that byte'),
        ('POP cell', '', ' cc', 'the same with a cell', 'at that byte'),
    ]),
    ('Store', [
        ('STA r', '', '+r', 'register = A', 'r + 1'),
        ('STA cell', '', ' cc', 'cell = A', 'cell'),
        ('STA M+', '', '', 'the byte at MAR = A', '+ 1'),
        ('STA (i)', '', '+i', 'the byte that i points to = A', 'at that byte'),
        ('STA (cell)', '', ' cc', 'the same with a cell', 'at that byte'),
        ('STC v,#n', '', '+v nn', 'register = n', 'v + 1'),
        ('STC cell,#n', '', ' cc nn', 'cell = n', 'cell + 1'),
        ('STC cell,#a,#b', '', ' cc aa bb', 'cell = a, the next cell = b', 'cell + 2'),
        ('STI #n', '', ' nn', 'the byte at MAR = n', '+ 1'),
        ('block', '', ' ... 00', 'n bytes, up to the first 0', '+ n'),
    ]),
    ('Do sums: put an op from the table for "op"', [
        ('op cell', '', '+f cc', 'A = A op cell', 'cell'),
        ('op #n', '', '+f nn', 'A = A op n', ''),
        ('op M+', '', '+f', 'A = A op the byte at MAR', '+ 1'),
        ('op A', '', '+f', 'A = A op A. ADD A shifts left', ''),
        ('SHR A', 'op A', '', 'A shifts right through the carry', ''),
        ('XOR v', '', '+v', 'A = A xor register', 'v + 1'),
        ('ADDS r', '', '+r', 'A and the register = A + register', 'r + 1'),
        ('ADCS v', '', '+v', 'the same, + carry', 'v + 1'),
        ('opS cell', '', '+f cc', 'A and the cell = A op cell', 'cell + 1'),
        ('opS M+', '', '+f', 'A and the byte at MAR = A op it', '+ 1'),
    ]),
    ('Count: A gets the new value too. The carry stays as it was', [
        ('INC r', '', '+r', 'register + 1', 'r + 1'),
        ('INC cell', '', ' cc', 'cell + 1', 'cell + 1'),
        ('INC M+', '', '', 'the byte at MAR + 1', '+ 1'),
        ('DEC cell', '', ' cc', 'cell - 1', 'at that byte'),
        ('DEC M+', '', '', 'the byte at MAR - 1', 'low new'),
    ]),
    ('Point MAR', [
        ('LDM cell', '', ' cc', 'at a cell', 'cell'),
        ('LML i', '', '+i', 'where i points, in page $FE', '$FE, value'),
        ('LML cell', '', ' cc', 'where a cell points, in page $FE', '$FE, value'),
        ('LML A', '', '', 'low half = A', 'low new'),
        ('LML #n', '', ' nn', 'low half = n', 'low new'),
        ('LML M+', '', '', 'low half = the byte at MAR', 'low new'),
        ('LML r,#p', '', '+r pp', 'low half = register, high half = p', 'both new'),
        ('LML A,#p', '', ' pp', 'low half = A, high half = p', 'both new'),
        ('LML #n,#p', '', ' nn pp', 'low half = n, high half = p', 'both new'),
        ('LML M+,#p', '', ' pp', 'low half = the byte at MAR, high = p', 'both new'),
        ('LML cell,#p', '', ' cc pp', 'low half = cell, high half = p', 'both new'),
        ('LMH A', '', '', 'high half = A', 'high new'),
        ('LMH #n', '', ' nn', 'high half = n', 'high new'),
        ('LMH M+', '', '', 'high half = the byte at MAR', 'high new'),
        ('LMP', '', '', 'high half = byte at MAR, low = A', 'both new'),
        ('INM', '', '', 'just on by one', '+ 1'),
    ]),
    ('Go somewhere', [
        ('Jcc label', '', '+c pp ll', 'jump, if the condition holds', ''),
        ('Jcc label', 'Jcc label (short)', '+c ll', 'the same, inside this page', ''),
        ('DISP', '', '+c', 'jump by the RAM byte at MAR', '+ 1'),
        ('LMPD', '', '', 'LMP, then DISP, in one', 'both new, + 1'),
        ('LMPD JNZ', '', '', 'LMP, then DISP JNZ', 'both new, + 1'),
        ('LMPD JNC', '', '', 'LMP, then DISP JNC', 'both new, + 1'),
        ('NXD i', '', '+i', 'pointer i + 1, then DISP. See below', 'both new, + 1'),
        ('CALL X', '', ' xx ....', 'way back to X\'s two cells. Go to X', 'X\'s cells + 2'),
        ('RET X', '', ' xx', 'go back by X\'s two cells', 'X\'s cells + 2'),
    ]),
]
BITS = [('0', 'LDA', 'INC', 'JMP', 'always'), ('1', 'AND', 'DEC', 'JCZ', 'JC or JZ'), ('2', 'OR', 'ORS', 'JZ', 'A = 0'), ('3', 'XOR', 'XORS', 'JNZ', 'A is not 0'),
        ('4', 'ADD', 'ADDS', 'JC', 'carry'), ('5', 'ADC', 'ADCS', 'JNC', 'no carry'), ('6', 'SUB', 'SUBS', 'JN', 'A is $80 up'), ('7', 'SBB', 'SBBS', 'JNN', 'below $80')]
KEY = [('r', 'a register, 0 to F: cell $FE00 to $FE0F'), ('v', 'a value register, 0 to 7'), ('i', 'an index register, 8 to F'), ('cell', 'any byte of page $FE, by its low byte'), ('M+', 'the RAM byte at MAR. MAR moves on by one'), ('#n', 'the next ROM byte'), ('#p', 'a page: the high half of an address')]
RULES = [
    'Only ADD, ADC, SUB, SBB and SHR change the carry. After SUB, carry on = it borrowed.',
    'Zero and negative are read from A itself. There are no flags for them.',
    '16 bits up: INC low, JNZ done, INC high. The assembler picks the short jump by itself.',
    'Push A: STA (i), INC i. A is then the pointer. Pop: POP i. All in page $FE.',
    'NXD: if the pointer came to a new page, the byte is in A and there was no jump. Then LDA i, LMPD.',
    'DISP: the low 5 bits of the byte are the page, and all 8 the low byte.',
    'Write to the UART with STA cell only. Never with M+ or STC.',
]
MEMORY = [('$0000-$FDFF', 'RAM, by MAR'), ('$FE00-$FE0F', 'the 16 registers'), ('$FE10-$FEEF', 'cells'), ('$FEF0-$FEF7', 'the expansion header'), ('$FEF8-$FEFF', 'the UART'), ('$FF00-$FFFF', 'RAM, by MAR')]
UART = [('F8', 'data'), ('F9', 'IER'), ('FA', 'FCR'), ('FB', 'LCR'), ('FC', 'MCR'), ('FD', 'LSR'), ('FE', 'MSR'), ('FF', 'scratch')]


NAMED = {c.written: c for c in steps.codes()}


def look(row):
    """One row of the sheet, with what gal/steps.txt knows: how it is written, the code, bytes, steps, what it does, MAR."""
    written, name, tail, does, mar = row
    c = NAMED[name or written]
    # what is added to the code begins at 8 for an index register, and at 2 for opS, for INC and DEC stand in the first two places
    base = c.first - (8 if tail.startswith('+i') else 2 if written.startswith('opS') else 0)
    n = ('1 + n', '1 + n') if written == 'block' else (c.bytes, c.steps)
    return written, f'{base:02X}{tail}', *n, does, mar


def check():
    """Every instruction that the machine has is on the sheet, and it shows as many bytes as there are."""
    rows = [row for _, rows in SHEET for row in rows]
    missing = set(NAMED) - {name or written for written, name, *_ in rows}
    assert not missing, missing
    for written, text, n, *_ in map(look, rows):
        if n.isdigit() and written != 'CALL X':
            assert len(text.split()) == int(n), (written, text, n)


def code_map():
    """What each code is, in short: (first, last, words). The single codes, which stand in no order, one by one."""
    out = []
    for c in steps.codes():
        name = {'Jcc label': 'Jcc long', 'Jcc label (short)': 'Jcc short'}.get(c.written, c.written)
        if c.last - c.first == 5:                           # opS: with INC and DEC before it
            out[-2:] = [(c.first - 2, c.last, name)]
        else:
            out.append((c.first, c.last, name))
    return out


def markdown():
    o = ['# Cheat sheet', '', 'Every instruction of VMH11, by what it is for. [`cheat-sheet.pdf`](cheat-sheet.pdf) is the same on one page, to print.', '[`instruction-set.md`](instruction-set.md) explains them. Codes are in hex.', '',
         '| | |', '|---|---|'] + [f'| `{a}` | {b} |' for a, b in KEY] + ['']
    for title, rows in SHEET:
        o += [f'## {title}', '', '| Write | Code | Bytes | Steps | What it does | MAR after |', '|---|---|---|---|---|---|']
        for w, t, b, s, does, mar in map(look, rows):
            o.append(f'| `{w}` | `{t}` | {b} | {s} | {does} | {mar} |')
        o.append('')
    o += ['## f and c: add them to the code', '', '| | op (f) | opS (f) | Jump (c) | Jumps if |', '|---|---|---|---|---|'] + [f'| {n} | `{a}` | `{b}` | `{c}` | {d} |' for n, a, b, c, d in BITS]
    o += ['', '`LDA A` is `SHR A`. DISP takes a condition too.', '', '## Worth remembering', ''] + [f'- {r}' for r in RULES]
    o += ['', '## From a code to its instruction', '', '| Eight or sixteen codes each | One code each | | |', '|---|---|---|---|']
    many = [f'`{a:02X}`-`{b:02X}` {w}' for a, b, w in code_map() if a != b]
    one = [f'`{a:02X}` {w}' for a, b, w in code_map() if a == b]
    for i in range(max(len(many), (len(one) + 2) // 3)):
        cells = [many[i:i + 1]] + [one[i + k * ((len(one) + 2) // 3):][:1] if i < (len(one) + 2) // 3 else [] for k in range(3)]
        o.append('| ' + ' | '.join(''.join(c) for c in cells) + ' |')
    o += ['', '## Memory', '', '| | |', '|---|---|'] + [f'| `{a}` | {b} |' for a, b in MEMORY] + ['', 'The UART\'s cells: ' + ', '.join(f'`{a}` {b}' for a, b in UART) + '.']
    return '\n'.join(o) + '\n\nMade by `tools/cheat_sheet.py`.\n'


def page():
    e = html.escape
    def section(title, rows):
        out = [f'<section><h2>{e(title)}</h2><table>']
        for w, t, b, s, does, mar in map(look, rows):
            out.append(f'<tr><td class=w>{e(w)}<td class=c>{e(t)}<td class=n>{b.replace(" ", "")}<td class=n>{s.replace(" ", "")}<td class=d>{e(does)}<td class=m>{e(mar)}')
        return ''.join(out) + '</table></section>'
    head = '<div class=hd><span class=w>write</span><span class=c>code</span><span class=n>bytes</span><span class=n>steps</span><span class=d>what it does</span><span class=m>MAR after</span></div>'
    bits = '<section class=box><h2>f and c: add them to the code</h2><table class=bits>' + ''.join(f'<tr><td class=k>{n}<td class=w>{a}<td class=w>{b}<td class=w>{c}<td>{e(d)}' for n, a, b, c, d in [('', 'op', 'opS', 'jump', 'jumps if')] + BITS) + '</table></section>'
    rules = '<section class=box><h2>Worth remembering</h2><ul>' + ''.join(f'<li>{e(r)}' for r in RULES) + '</ul></section>'
    map_box = '<section class=box><h2>From a code to its instruction</h2><div class=map>' + ''.join(f'<span><b>{a:02X}{"-" + format(b, "02X") if b > a else ""}</b> {e(w)}</span>' for a, b, w in code_map()) + '</div></section>'
    memory = '<section class=box><h2>Memory, and the UART\'s cells</h2><table class=mem>' + ''.join(f'<tr><td class=c>{a}<td>{e(b)}' for a, b in MEMORY) + '</table><div class=uart>' + ''.join(f'<span><b>{a}</b> {b}</span>' for a, b in UART) + '</div></section>'
    key = '<div class=key>' + ''.join(f'<span><b>{e(a)}</b> {e(b)}</span>' for a, b in KEY) + '</div>'
    S = [section(*s) for s in SHEET]
    return f'''<!DOCTYPE html><html lang=en><meta charset=utf-8><meta name=viewport content="width=device-width"><title>VMH11 cheat sheet</title><style>
@page{{size:letter landscape;margin:8mm}}*{{box-sizing:border-box}}body{{font:7.2pt/1.22 "Helvetica Neue",Helvetica,Arial,sans-serif;color:#111;background:#fff;margin:0 auto;max-width:263mm}}
header{{display:flex;gap:14pt;align-items:baseline;border-bottom:1.2pt solid #111;padding-bottom:2.5pt;margin-bottom:3pt}}h1{{font-size:14pt;margin:0;letter-spacing:.3pt}}header p{{margin:0;color:#444}}
.key{{display:flex;flex-wrap:wrap;gap:1pt 12pt;margin-bottom:3pt}}.key b,.map b{{font-family:Menlo,"DejaVu Sans Mono",monospace;font-size:7.2pt}}.map b{{font-size:6.6pt}}
main{{display:grid;grid-template-columns:1fr 1fr;gap:0 6mm}}h2{{font-size:8pt;margin:3.5pt 0 .5pt;padding:1pt 4pt;background:#e4e9ee}}table{{border-collapse:collapse;width:100%;table-layout:fixed}}td{{padding:.3pt 3pt;border-bottom:.3pt solid #ccc;vertical-align:top}}
.w,.c{{font-family:Menlo,"DejaVu Sans Mono",monospace;font-size:7.1pt}}td.w{{width:25mm;font-weight:700}}td.c{{width:20.5mm}}td.n{{width:8mm;text-align:center}}td.m{{width:20mm;color:#333}}
.hd{{display:flex;color:#666;font-size:6.5pt;margin-top:1pt}}.hd span{{padding:0 3pt;font:inherit}}.hd .w{{width:25mm}}.hd .c{{width:20.5mm}}.hd .n{{width:8mm;text-align:center;padding:0}}.hd .d{{flex:1}}.hd .m{{width:20mm}}
.bits td.k{{width:5mm;font-weight:700;text-align:center}}.bits td.w{{width:11mm}}.bits tr:first-child td{{color:#666;font:6.5pt Arial}}ul{{margin:2pt 0;padding-left:11pt}}li{{margin:.6pt 0}}
.map{{display:grid;grid-template-columns:repeat(6,auto);grid-auto-flow:column;grid-template-rows:repeat(9,auto);gap:0 4pt;font-size:6.8pt;padding:2pt 4pt}}.two{{display:grid;grid-template-columns:.82fr 1fr;gap:0 4mm;align-items:start}}
.mem td.c{{width:23mm}}.uart{{display:grid;grid-template-columns:1fr 1fr;grid-auto-flow:column;grid-template-rows:repeat(4,auto);padding:2pt 4pt}}.uart b{{font-family:Menlo,"DejaVu Sans Mono",monospace;font-size:7.2pt}}
@media screen{{body{{padding:10px}}}}@media screen and (max-width:800px){{main,.two{{grid-template-columns:1fr}}body{{font-size:12px}}.w,.c,.key b,.map b{{font-size:11px}}h2{{font-size:13px}}td.w,.hd .w{{width:27%}}td.c,.hd .c{{width:21%}}td.n,.hd .n{{width:8%}}td.m,.hd .m{{width:17%}}.hd,.hd span{{font-size:9.5px}}.bits td.w{{width:16%}}.bits td.k{{width:8%}}.map{{grid-template-columns:repeat(2,1fr);grid-template-rows:repeat(27,auto)}}}}
</style><header><h1>VMH11</h1><p>Every instruction, by what it is for. Codes are in hex. A step is 135.6 ns.</p></header>{key}
<main><div>{head}{S[0]}{S[1]}{S[2]}{S[3]}{rules}</div><div>{head}{S[4]}{S[5]}{map_box}<div class=two>{bits}{memory}</div></div></main></html>'''


if __name__ == '__main__':
    check()
    open(os.path.join(DOCS, 'cheat-sheet.md'), 'w').write(markdown())
    where = os.path.join(DOCS, 'cheat-sheet.html')
    open(where, 'w').write(page())
    if '--pdf' in sys.argv:
        from playwright.sync_api import sync_playwright
        with sync_playwright() as p:
            b = p.chromium.launch(executable_path='/usr/bin/google-chrome') if os.path.exists('/usr/bin/google-chrome') else p.chromium.launch()
            t = b.new_page()
            t.goto('file://' + os.path.abspath(where))
            t.pdf(path=where[:-5] + '.pdf', prefer_css_page_size=True, print_background=True)
            b.close()
