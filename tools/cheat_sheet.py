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
# written, first code, how it is shown, what it does, where MAR is after it ('' = as it was)
SHEET = [
    ('Load A', [
        ('LDA r', 0x80, '80+r', 'A = register', 'r + 1'),
        ('LDA cell', 0x18, '18 cc', 'A = cell', 'cell'),
        ('LDA #n', 0x08, '08 nn', 'A = n', ''),
        ('LDA M+', 0x10, '10', 'A = the byte at MAR', '+ 1'),
        ('LMPA', 0x5C, '5C', 'LMP, then LDA M+, in one', 'both new, + 1'),
        ('POP i', 0xE8, 'E0+i', 'i - 1, then A = the byte it points to', 'at that byte'),
        ('POP cell', 0x64, '64 cc', 'the same with a cell', 'at that byte'),
    ]),
    ('Store', [
        ('STA r', 0x90, '90+r', 'register = A', 'r + 1'),
        ('STA cell', 0x5B, '5B cc', 'cell = A', 'cell'),
        ('STA M+', 0x58, '58', 'the byte at MAR = A', '+ 1'),
        ('STA (i)', 0xF8, 'F0+i', 'the byte that i points to = A', 'at that byte'),
        ('STA (cell)', 0x5F, '5F cc', 'the same with a cell', 'at that byte'),
        ('STC v,#n', 0xD0, 'D0+v nn', 'register = n', 'v + 1'),
        ('STC cell,#n', 0x60, '60 cc nn', 'cell = n', 'cell + 1'),
        ('STC cell,#a,#b', 0x61, '61 cc aa bb', 'cell = a, the next cell = b', 'cell + 2'),
        ('STI #n', 0x59, '59 nn', 'the byte at MAR = n', '+ 1'),
        ('block', 0x5D, '5D ... 00', 'n bytes to MAR and up, to the first 0', '+ n'),
    ]),
    ('Do sums: put an op from the table for "op"', [
        ('op cell', 0x18, '18+f cc', 'A = A op cell', 'cell'),
        ('op #n', 0x08, '08+f nn', 'A = A op n', ''),
        ('op M+', 0x10, '10+f', 'A = A op the byte at MAR', '+ 1'),
        ('op A', 0x00, '00+f', 'A = A op A. ADD A shifts left', ''),
        ('SHR A', 0x00, '00', 'A shifts right through the carry', ''),
        ('XOR v', 0xE0, 'E0+v', 'A = A xor register', 'v + 1'),
        ('ADDS r', 0xB0, 'B0+r', 'A and the register = A + register', 'r + 1'),
        ('ADCS v', 0xF0, 'F0+v', 'the same, + carry', 'v + 1'),
        ('opS cell', 0x22, '20+f cc', 'A and the cell = A op cell', 'cell + 1'),
        ('opS M+', 0x2A, '28+f', 'A and the byte at MAR = A op it', '+ 1'),
    ]),
    ('Count: A gets the new value too. The carry stays as it was', [
        ('INC r', 0xA0, 'A0+r', 'register + 1', 'r + 1'),
        ('INC cell', 0x20, '20 cc', 'cell + 1', 'cell + 1'),
        ('INC M+', 0x28, '28', 'the byte at MAR + 1', '+ 1'),
        ('DEC cell', 0x21, '21 cc', 'cell - 1', 'at that byte'),
        ('DEC M+', 0x29, '29', 'the byte at MAR - 1', 'low new'),
    ]),
    ('Point MAR', [
        ('LDM cell', 0x53, '53 cc', 'at a cell', 'cell'),
        ('LML i', 0xD8, 'D0+i', 'where i points, in page $FE', '$FE, value'),
        ('LML cell', 0x4B, '4B cc', 'where a cell points, in page $FE', '$FE, value'),
        ('LML A', 0x48, '48', 'low half = A', 'low new'),
        ('LML #n', 0x49, '49 nn', 'low half = n', 'low new'),
        ('LML M+', 0x4A, '4A', 'low half = the byte at MAR', 'low new'),
        ('LML r,#p', 0xC0, 'C0+r pp', 'low half = register, high half = p', 'both new'),
        ('LML x,#p', 0x4C, '4C+x .. pp', 'the same. x: 0 A, 1 #n, 2 M+, 3 cell', 'both new'),
        ('LMH A', 0x50, '50', 'high half = A', 'high new'),
        ('LMH #n', 0x51, '51 nn', 'high half = n', 'high new'),
        ('LMH M+', 0x52, '52', 'high half = the byte at MAR', 'high new'),
        ('LMP', 0x54, '54', 'high half = byte at MAR, low = A', 'both new'),
        ('INM', 0x5A, '5A', 'just on by one', '+ 1'),
    ]),
    ('Go somewhere', [
        ('Jcc label', 0x30, '30+c pp ll', 'jump, if the condition holds', ''),
        ('Jcc label', 0x38, '38+c ll', 'the same, inside this page', ''),
        ('DISP', 0x40, '40+c', 'jump by the RAM byte at MAR', '+ 1'),
        ('LMPD', 0x57, '57', 'LMP, then DISP, in one', 'both new, + 1'),
        ('LMPD JNZ', 0x56, '56', 'LMP, then DISP JNZ', 'both new, + 1'),
        ('LMPD JNC', 0x55, '55', 'LMP, then DISP JNC', 'both new, + 1'),
        ('CALL X', 0x62, '62 xx ....', 'way back to X\'s two cells. Go to X', 'X\'s cells + 2'),
        ('RET X', 0x63, '63 xx', 'go back by X\'s two cells', 'X\'s cells + 2'),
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
    'DISP: the low 5 bits of the byte are the page, and all 8 the low byte.',
    'Write to the UART with STA cell only. Never with M+ or STC.',
]
MEMORY = [('$0000-$FDFF', 'RAM, by MAR'), ('$FE00-$FE0F', 'the 16 registers'), ('$FE10-$FEEF', 'cells'), ('$FEF0-$FEF7', 'the expansion header'), ('$FEF8-$FEFF', 'the UART'), ('$FF00-$FFFF', 'RAM, by MAR')]
UART = [('F8', 'data'), ('F9', 'IER'), ('FA', 'FCR'), ('FB', 'LCR'), ('FC', 'MCR'), ('FD', 'LSR'), ('FE', 'MSR'), ('FF', 'scratch')]
MAP = [('00', 'op A'), ('08', 'op #n'), ('10', 'op M+'), ('18', 'op cell'), ('20', 'opS cell'), ('28', 'opS M+'), ('30', 'Jcc long'), ('38', 'Jcc short'), ('40', 'DISP'), ('48', 'LML'), ('50', 'LMH, LDM, LMP(D)'), ('58', 'stores, INM, LMPA'), ('60', 'STC CALL RET POP'), ('68', 'free'), ('70', 'free'), ('78', 'free'),
       ('80', 'LDA r'), ('90', 'STA r'), ('A0', 'INC r'), ('B0', 'ADDS r'), ('C0', 'LML r,#p'), ('D0', 'STC v / LML i'), ('E0', 'XOR v / POP i'), ('F0', 'ADCS v / STA (i)')]


def counts(code, written):
    c = steps.by_code()[code][0]
    if written == 'block':
        return '1 + n', '1 + n'
    if written == 'LML x,#p':
        return '2-3', '3-4'
    return c.bytes, c.steps


def check():
    """Every code that the machine has is on the sheet."""
    known, shown = steps.codes(), set()
    for _, rows in SHEET:
        for written, code, text, _, _ in rows:
            shown.add(steps.by_code()[code][0].step)
            if '+' not in text.split()[0]:
                assert int(text[:2], 16) == code, written
            else:
                assert int(text[:2], 16) <= code <= int(text[:2], 16) + 15, written
            n = counts(code, written)[0]
            if n.isdigit() and written not in ('CALL X',):
                assert len(text.replace(',', '').split()) == int(n), (written, text, n)
    missing = {c.written for c in known if c.step not in shown} - {'LML #n,#p', 'LML M+,#p', 'LML cell,#p'}
    assert not missing, missing


def markdown():
    o = ['# Cheat sheet', '', 'Every instruction of VMH11, by what it is for. [`cheat-sheet.pdf`](cheat-sheet.pdf) is the same on one page, to print.', '[`instruction-set.md`](instruction-set.md) explains them. Codes are in hex.', '',
         '| | |', '|---|---|'] + [f'| `{a}` | {b} |' for a, b in KEY] + ['']
    for title, rows in SHEET:
        o += [f'## {title}', '', '| Write | Code | Bytes | Steps | What it does | MAR after |', '|---|---|---|---|---|---|']
        for w, c, t, does, mar in rows:
            b, s = counts(c, w)
            o.append(f'| `{w}` | `{t}` | {b} | {s} | {does} | {mar} |')
        o.append('')
    o += ['## f and c: add them to the code', '', '| | op (f) | opS (f) | Jump (c) | Jumps if |', '|---|---|---|---|---|'] + [f'| {n} | `{a}` | `{b}` | `{c}` | {d} |' for n, a, b, c, d in BITS]
    o += ['', '`LDA A` is `SHR A`. DISP takes a condition too.', '', '## Worth remembering', ''] + [f'- {r}' for r in RULES]
    o += ['', '## From a code to its instruction', '', '| 8 codes each | 8 codes each | 16 codes each |', '|---|---|---|']
    for i in range(8):
        a, b, c = MAP[i], MAP[i + 8], MAP[i + 16]
        o.append(f'| `{a[0]}` {a[1]} | `{b[0]}` {b[1]} | `{c[0]}` {c[1]} |')
    o += ['', '## Memory', '', '| | |', '|---|---|'] + [f'| `{a}` | {b} |' for a, b in MEMORY] + ['', 'The UART\'s cells: ' + ', '.join(f'`{a}` {b}' for a, b in UART) + '.']
    return '\n'.join(o) + '\n\nMade by `tools/cheat_sheet.py`.\n'


def page():
    e = html.escape
    def section(title, rows):
        out = [f'<section><h2>{e(title)}</h2><table>']
        for w, c, t, does, mar in rows:
            b, s = counts(c, w)
            out.append(f'<tr><td class=w>{e(w)}<td class=c>{e(t)}<td class=n>{b.replace(" ", "")}<td class=n>{s.replace(" ", "")}<td class=d>{e(does)}<td class=m>{e(mar)}')
        return ''.join(out) + '</table></section>'
    head = '<div class=hd><span class=w>write</span><span class=c>code</span><span class=n>bytes</span><span class=n>steps</span><span class=d>what it does</span><span class=m>MAR after</span></div>'
    bits = '<section class=box><h2>f and c: add them to the code</h2><table class=bits>' + ''.join(f'<tr><td class=k>{n}<td class=w>{a}<td class=w>{b}<td class=w>{c}<td>{e(d)}' for n, a, b, c, d in [('', 'op', 'opS', 'jump', 'jumps if')] + BITS) + '</table></section>'
    rules = '<section class=box><h2>Worth remembering</h2><ul>' + ''.join(f'<li>{e(r)}' for r in RULES) + '</ul></section>'
    code_map = '<section class=box><h2>From a code to its instruction</h2><div class=map>' + ''.join(f'<span><b>{a}</b> {e(b)}</span>' for a, b in MAP) + '</div></section>'
    memory = '<section class=box><h2>Memory, and the UART\'s cells</h2><div class=two><table class=mem>' + ''.join(f'<tr><td class=c>{a}<td>{e(b)}' for a, b in MEMORY) + '</table><div class=uart>' + ''.join(f'<span><b>{a}</b> {b}</span>' for a, b in UART) + '</div></div></section>'
    key = '<div class=key>' + ''.join(f'<span><b>{e(a)}</b> {e(b)}</span>' for a, b in KEY) + '</div>'
    S = [section(*s) for s in SHEET]
    return f'''<!DOCTYPE html><html lang=en><meta charset=utf-8><meta name=viewport content="width=device-width"><title>VMH11 cheat sheet</title><style>
@page{{size:letter landscape;margin:8mm}}*{{box-sizing:border-box}}body{{font:7.5pt/1.26 "Helvetica Neue",Helvetica,Arial,sans-serif;color:#111;background:#fff;margin:0 auto;max-width:263mm}}
header{{display:flex;gap:14pt;align-items:baseline;border-bottom:1.2pt solid #111;padding-bottom:2.5pt;margin-bottom:3pt}}h1{{font-size:14pt;margin:0;letter-spacing:.3pt}}header p{{margin:0;color:#444}}
.key{{display:flex;flex-wrap:wrap;gap:1pt 12pt;margin-bottom:3pt}}.key b,.map b{{font-family:Menlo,"DejaVu Sans Mono",monospace;font-size:7.2pt}}
main{{display:grid;grid-template-columns:1fr 1fr;gap:0 6mm}}h2{{font-size:8pt;margin:3.5pt 0 .5pt;padding:1pt 4pt;background:#e4e9ee}}table{{border-collapse:collapse;width:100%;table-layout:fixed}}td{{padding:.45pt 3pt;border-bottom:.3pt solid #ccc;vertical-align:top}}
.w,.c{{font-family:Menlo,"DejaVu Sans Mono",monospace;font-size:7.1pt}}td.w{{width:25mm;font-weight:700}}td.c{{width:20.5mm}}td.n{{width:8mm;text-align:center}}td.m{{width:20mm;color:#333}}
.hd{{display:flex;color:#666;font-size:6.5pt;margin-top:1pt}}.hd span{{padding:0 3pt;font:inherit}}.hd .w{{width:25mm}}.hd .c{{width:20.5mm}}.hd .n{{width:8mm;text-align:center;padding:0}}.hd .d{{flex:1}}.hd .m{{width:20mm}}
.bits td.k{{width:5mm;font-weight:700;text-align:center}}.bits td.w{{width:11mm}}.bits tr:first-child td{{color:#666;font:6.5pt Arial}}ul{{margin:2pt 0;padding-left:11pt}}li{{margin:.6pt 0}}
.map{{display:grid;grid-template-columns:.9fr 1.35fr 1.25fr;grid-auto-flow:column;grid-template-rows:repeat(8,auto);gap:0 4pt;padding:2pt 4pt}}.two{{display:grid;grid-template-columns:.82fr 1fr;gap:0 4mm}}
.mem td.c{{width:23mm}}.uart{{display:grid;grid-template-columns:1fr 1fr;grid-auto-flow:column;grid-template-rows:repeat(4,auto);padding:2pt 4pt}}.uart b{{font-family:Menlo,"DejaVu Sans Mono",monospace;font-size:7.2pt}}
@media screen{{body{{padding:10px}}}}@media screen and (max-width:800px){{main,.two{{grid-template-columns:1fr}}body{{font-size:12px}}.w,.c,.key b,.map b{{font-size:11px}}h2{{font-size:13px}}td.w,.hd .w{{width:27%}}td.c,.hd .c{{width:21%}}td.n,.hd .n{{width:8%}}td.m,.hd .m{{width:17%}}.hd,.hd span{{font-size:9.5px}}.bits td.w{{width:16%}}.bits td.k{{width:8%}}.map{{grid-template-columns:repeat(2,1fr);grid-template-rows:repeat(12,auto)}}}}
</style><header><h1>VMH11</h1><p>Every instruction, by what it is for. Codes are in hex. A step is 135.6 ns.</p></header>{key}
<main><div>{head}{S[0]}{S[1]}{S[2]}{S[3]}{rules}</div><div>{head}{S[4]}{S[5]}<div class=two>{bits}<div>{code_map}</div></div>{memory}</div></main></html>'''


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
