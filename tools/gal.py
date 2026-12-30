#!/usr/bin/env python3
"""Turn a GAL22V10 .pld file into a .jed fuse file.

    python3 tools/gal.py gal/*.pld

The source format is GALasm's, so GALasm can assemble the same files. Only what
these files need is here: the 22V10, and the suffixes .R (registered) and .E
(output enable).

How a 22V10 is laid out: 132 rows of 44 fuses. Each row is one product term, an
AND of any of the chip's 22 signals or their complements. A fuse of 0 connects a
signal to the row, and a fuse of 1 leaves it out. Each output owns one row for
its output enable and then 8 to 16 rows that are ORed together.
"""
import re
import sys

ROWS, COLS = 132, 44

# The even column each pin drives. The next column is its complement.
COLUMN = {1: 0, 2: 4, 3: 8, 4: 12, 5: 16, 6: 20, 7: 24, 8: 28, 9: 32, 10: 36, 11: 40, 13: 42,
          14: 38, 15: 34, 16: 30, 17: 26, 18: 22, 19: 18, 20: 14, 21: 10, 22: 6, 23: 2}

# How many product terms each output can OR together, and the row where it starts.
TERMS = {23: 8, 22: 10, 21: 12, 20: 14, 19: 16, 18: 16, 17: 14, 16: 12, 15: 10, 14: 8}
FIRST_ROW = {}
row = 1                                 # row 0 is the reset term
for pin in range(23, 13, -1):
    FIRST_ROW[pin] = row                # the enable row; the sum starts one below it
    row += TERMS[pin] + 1


def parse(text):
    """Return the signature, the pins (a list of (name, is_active_low)) and the equations."""
    lines = text.split('\n')
    if lines[0].split()[0] != 'GAL22V10':
        raise SystemExit('only the GAL22V10 is supported')
    body = '\n'.join(line.split(';')[0] for line in lines[2:]).split('DESCRIPTION')[0]
    words = body.split()
    pins = [(name.lstrip('/'), name.startswith('/')) for name in words[:24]]
    rest = ' '.join(words[24:])
    equations = []
    # An equation runs until the next "NAME =" begins.
    for match in re.finditer(r'(/?)(\w+)(?:\.(\w))? = (.*?)(?=(?: /?\w+(?:\.\w)? =)|$)', rest):
        negated, name, suffix, sum_ = match.groups()
        terms = [term.replace('*', ' ').split() for term in sum_.split('+')]
        equations.append((bool(negated), name, suffix, terms))
    return lines[1][:8], pins, equations


def assemble(text):
    """Return (fuses, report). Fuses are a list of 5892 zeros and ones."""
    signature, pins, equations = parse(text)
    number = {name: i + 1 for i, (name, _) in enumerate(pins) if name != 'NC'}
    active_low = {i + 1: low for i, (_, low) in enumerate(pins)}

    registered, high, outputs = {}, {}, set()
    for negated, name, suffix, _ in equations:
        if name in ('AR', 'SP') or suffix == 'E':
            continue
        pin = number[name]
        outputs.add(pin)
        registered[pin] = suffix == 'R'
        high[pin] = negated == active_low[pin]      # two inversions cancel out

    array = [[1] * COLS for _ in range(ROWS)]
    report = {}

    def connect(row, terms):
        for word in terms:
            name = word.lstrip('/')
            pin = number[name]
            inverted = word.startswith('/') != active_low[pin]
            # An active-high register feeds back its complement, so flip it here.
            if registered.get(pin) and high[pin]:
                inverted = not inverted
            array[row][COLUMN[pin] + inverted] = 0

    has_reset = has_preset = False
    for negated, name, suffix, terms in equations:
        if name == 'AR':
            connect(0, terms[0])
            has_reset = True
        elif name == 'SP':
            connect(ROWS - 1, terms[0])
            has_preset = True
        elif suffix == 'E':
            connect(FIRST_ROW[number[name]], terms[0])
        else:
            pin = number[name]
            if len(terms) > TERMS[pin]:
                raise SystemExit(f'{name}: {len(terms)} terms, but pin {pin} has room for {TERMS[pin]}')
            first = FIRST_ROW[pin] + 1
            for i in range(TERMS[pin]):
                if i < len(terms):
                    connect(first + i, terms[i])
                else:
                    array[first + i] = [0] * COLS   # an unused term must never be true
            report[name] = (pin, len(terms), TERMS[pin])

    # Rows that nobody uses are cleared, which makes them never true.
    for pin in range(14, 24):
        if pin not in outputs:
            for r in range(FIRST_ROW[pin], FIRST_ROW[pin] + TERMS[pin] + 1):
                array[r] = [0] * COLS
    if not has_reset:
        array[0] = [0] * COLS
    if not has_preset:
        array[ROWS - 1] = [0] * COLS

    # Two more fuses per output: S0 = active high, S1 = not registered.
    used_as_input = {number[w.lstrip('/')] for _, _, _, ts in equations for t in ts for w in t}
    settings = []
    for pin in range(23, 13, -1):
        if pin in outputs:
            settings += [int(high[pin]), int(not registered[pin])]
        else:
            settings += [0, int(pin in used_as_input)]

    bits = ''.join(f'{ord(c):08b}' for c in signature).ljust(64, '0')
    return [f for r in array for f in r] + settings + [int(b) for b in bits], report


def jedec(fuses):
    """Write the fuses in the standard JEDEC format that device programmers read."""
    out = ['\x02', 'Used Program:   tools/gal.py', 'GAL-Assembler:  tools/gal.py', 'Device:         GAL22V10', '',
           '*F0', '*G0', f'*QF{len(fuses)}']
    text = ''.join(map(str, fuses))
    for r in range(ROWS):
        line = text[r * COLS:(r + 1) * COLS]
        if '1' in line:
            out.append(f'*L{r * COLS:04d} {line}')
    out.append(f'*L5808 {text[5808:5828]}')
    out.append(f'*L5828 {text[5828:5892]}')
    checksum = sum(fuse << (i % 8) for i, fuse in enumerate(fuses)) & 0xFFFF
    out += [f'*C{checksum:04x}', '*']
    body = '\n'.join(out) + '\n\x03'
    return body + f'{sum(body.encode()) & 0xFFFF:04x}\n'


if __name__ == '__main__':
    for path in sys.argv[1:]:
        fuses, report = assemble(open(path).read())
        with open(path[:-4] + '.jed', 'w', newline='') as f:
            f.write(jedec(fuses))
        fullest = max(report.values(), key=lambda r: r[1] / r[2])
        print(f'{path}: {len(report)} outputs, fullest is pin {fullest[0]} with {fullest[1]} of {fullest[2]} terms')
