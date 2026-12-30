"""Where the steps go, by kind of work. python3 experiments/6809-speed/shares.py FILE ...
Each FILE is a MODEL_PROFILE of tools/m6809_bench.c in mode flex: the steps by the ROM's own addresses. The listing
in 6809.json says which line of the source each address is, and the lines are sorted by the macro that made them, by
the section they stand in, and by what they store. With several files each counts alike."""
import json, re, struct, sys
L = json.load(open('banks/computers/flex/6809.json'))['listing']
kind_of = {}                             # {a ROM address: what its instruction is for}
macro = None; inside = first = False; block = ''
for at, code, text, kind in L:
    t = text.strip()
    if kind == 'source':
        if t.startswith('; ===='): inside = not inside; first = inside          # a section's head: its first line names it
        elif t.startswith(';  ') and inside and first: block = t[3:]; first = False
        w = t.split(';')[0].split()
        macro = w[0] if w and not w[0].endswith(':') else (w[1] if len(w) > 1 else None)
    if not code or kind == 'pad' or at is None: continue
    x = re.sub(r'^\w+:\s*', '', text.split(';')[0].strip())
    if macro in ('NEXT', 'NEXT1', 'NEXT0') and kind == 'made': c = 'going to the next instruction'
    elif macro in ('IDX', 'IDX2') and kind == 'made' or x == 'RET IDX': c = "to the postbyte's place, and on to the instruction"
    elif block.startswith('The postbytes'): c = "working out the postbyte's address"
    elif re.match(r'JMP ON\d+', x): c = 'jumps that the assembler put in'
    elif re.match(r'(STA|STC|STI|ORS) (NF|ZF|VF|CF|HF|VA|VR)\b', x) or x == 'SBB A' or x.startswith('STA VB'): c = 'the flags'
    elif re.match(r'LML \w+,#>SCR', x) or x == 'LMH M+': c = 'getting ready to store through a pointer'
    elif block.startswith(('The code $01', "FLEX's two", 'Starting FLEX', 'The SD card', 'After a reset', 'A code that')): c = "the ROM's own work for FLEX: files, the card, the terminal"
    else: c = "the instructions' own work"
    for i in range(len(code)): kind_of[at + i] = c
share = {}
for f in sys.argv[1:]:
    steps = struct.unpack('<16384Q', open(f, 'rb').read()[:131072]); all_ = sum(steps)
    for a, n in enumerate(steps):
        if n: share[kind_of.get(a, '?')] = share.get(kind_of.get(a, '?'), 0) + n / all_ / len(sys.argv[1:])
for k, v in sorted(share.items(), key=lambda kv: -kv[1]): print(f'{100 * v:5.1f}%  {k}')
