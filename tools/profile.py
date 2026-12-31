#!/usr/bin/env python3
"""Where the steps go, by routine, while programs run on the fast model.

    python3 tools/profile.py b8s [--rom NAME]       # B8Script: the eight speed runs, and all its games and programs
    python3 tools/profile.py basic                  # BASIC: the seven benchmarks, and the programs in banks/languages/basic/programs
    python3 tools/profile.py lisp                   # Lisp: the rows of tools/bench_lisp.py, and the other programs in banks/languages/lisp/programs
    python3 tools/profile.py b8s --lines 60         # and the 60 busiest instructions, with their lines of source
    python3 tools/profile.py basic --keep FILE      # and keep the counts, for sums of your own
    python3 tools/profile.py basic --kept FILE      # run nothing: show the counts that were kept
    python3 tools/profile.py basic --listing        # the whole listing, with each instruction's steps and times

The model counts the steps of every instruction by its address (MODEL_PROFILE: see tools/model.c).
Here they are added up by routine. A routine is a label and the labels after it that are its own:
NEXTP is NEXT's, and MUL1 is H_MUL's. In a source that names its places, PLACE begins a routine too, and
the routines are those of the source, wherever their pieces went.

For BASIC the steps of typing a program in are taken off again, as tools/bench_basic.py does, so what
is left is the run alone. B8Script's runs start with the program in RAM.

Two sets of runs are kept apart, so that it shows when something is fast only in the benchmarks.
A run that does not end by itself (a game that never stops) is left out: its budget of steps would
stop it, and a faster ROM gets further in the same budget. So each set is the same work whatever
the ROM, and its steps can be held against another build's, if both have the same number of runs.
"""
import argparse
import array
import json
import os
import re
import sys
import tempfile

import harness_vmh11
import places

ROOT = harness_vmh11.ROOT


def counts(path):
    """The model's file: 16,384 counts of steps, 16,384 of times, and how many runs they are from."""
    a = array.array('Q')
    with open(path, 'rb') as f:
        a.frombytes(f.read())
    os.remove(path)
    return list(a[:16384]), list(a[16384:32768]), a[32768]


def profiled(work):
    """Run work() with the model counting, and give back its counts."""
    path = tempfile.mktemp(suffix='.prof')
    os.environ['MODEL_PROFILE'] = path
    try:
        work()
    finally:
        del os.environ['MODEL_PROFILE']
    return counts(path)


def less(a, b):
    return [x - y for x, y in zip(a[0], b[0])], [x - y for x, y in zip(a[1], b[1])], a[2]


def plus(a, b):
    return [x + y for x, y in zip(a[0], b[0])], [x + y for x, y in zip(a[1], b[1])], a[2] + b[2]


def quiet(work):
    """Run work() with what it prints thrown away."""
    def inner():
        out, sys.stdout = sys.stdout, open(os.devnull, 'w')
        try:
            work()
        finally:
            sys.stdout = out
    return inner


def b8s_sets(rom, clone):
    import run_b8s
    run_b8s.ROM = rom
    sys.path.insert(0, os.path.join(clone, 'B8Script-interpreters', 'testing'))
    import gamecheck

    def games():                                        # as run_b8s.py games does, with the same keys, but for fifty
        for path in gamecheck.programs_for([]):         #   times as long, so that what ends at all ends here
            name = os.path.basename(path)
            keys = gamecheck.KEYS.get(os.path.splitext(name)[0], gamecheck.INP)
            harness_vmh11.Run(open(path, 'rb').read(), keys, maxsteps=3_000_000_000, rom=rom).run()
    return [('the eight speed runs', profiled(quiet(lambda: run_b8s.bench(clone)))),
            ('the games and programs', profiled(games))]


def basic_sets(rom):
    import bench_basic
    import harness_basic
    import test_basic_core

    def typed(keys, steps=3_000_000_000):
        return profiled(lambda: harness_basic.run(keys, maxsteps=steps, rom=rom))

    bench = progs = ([0] * 16384, [0] * 16384, 0)
    for name, lines in bench_basic.PROGRAMS:
        text = ''.join(line + '\r' for line in lines).encode()
        bench = plus(bench, less(typed(text + b'RUN\r'), typed(text)))
    for name, answers in test_basic_core.PROGRAMS:
        with open(os.path.join(places.programs('basic'), name + '.BAS'), 'rb') as f:
            text = f.read()
        progs = plus(progs, less(typed(test_basic_core.program_keys(name, answers), test_basic_core.PROGRAM_STEPS), typed(text)))
    return [('the seven benchmarks', bench), ('the five programs', progs)]


def lisp_sets(rom):
    import bench_lisp
    import harness_lisp

    def typed(text):
        return profiled(lambda: harness_lisp.run(text.replace('\n', '\r').encode(), rom=rom))

    bench = ([0] * 16384, [0] * 16384, 0)
    for name, stars, before, line in bench_lisp.ROWS:
        if stars:
            bench = plus(bench, less(typed(before + line + '\n'), typed(before)))
    eliza, nothing = bench_lisp.program('ELIZA'), typed('')
    talk = '(eliza)\ni am sad about my mother\nyou are a machine\ni dream of cells\nbye\n'
    return [('the benchmarks', bench), ('ELIZA', less(typed(eliza + talk), typed(eliza))), ('typing ELIZA in', less(typed(eliza), nothing)),
            ('power-on', nothing)]


def routines(listing):
    """[name, how many bytes] for each routine, and for each address the index of its routine."""
    if any(re.match(r'\s+PLACE \S', text) for _, _, text, _ in listing):
        return places_of(listing)
    starts = []
    stem = None
    for address, code, text, kind in listing:
        m = re.match(r'([A-Z_][A-Z0-9_]*):', text) if kind == 'source' else None
        if not m or address >= 16384:
            continue
        name = m.group(1)
        short = name[2:] if name.startswith('H_') else name
        if stem and short.startswith(stem) and len(short) <= len(stem) + 2:
            continue                                    # one of the last routine's own labels
        stem = short.rstrip('0123456789') or short
        if starts and starts[-1][0] == address:
            starts[-1] = (address, starts[-1][1])       # two names for one place: the first one
        else:
            starts.append((address, name))
    owner, at = [0] * 16384, -1
    for a in range(16384):
        while at + 1 < len(starts) and starts[at + 1][0] <= a:
            at += 1
        owner[a] = max(at, 0)
    ends = [address for address, name in starts[1:]] + [max(a + len(code) for a, code, text, kind in listing if a is not None and a < 16384)]
    return [[name, end - address] for (address, name), end in zip(starts, ends)], owner


def places_of(listing):
    """The same for a source with a PLACE for each code: its pieces stand anywhere, but its listing is in the source's order. The handlers of the digits
    and of the letters are counted together, for they are the same lines written out."""
    found, index, owner, stem, wait = [], {}, [0] * 16384, None, False

    def go(name):
        if name not in index:
            index[name] = len(found)
            found.append([name, 0])
        return index[name]
    at = go('?')
    for address, code, text, kind in listing:
        place = re.match(r'\s+PLACE \$(\w\w)\b', text) if kind == 'source' else None
        label = re.match(r'([A-Z_][A-Z0-9_]*):', text) if kind == 'source' else None
        if place:
            c = chr(int(place[1], 16))
            name = '0 to 9' if c.isdigit() else 'a to z' if 'a' <= c <= 'z' else 'A to Z' if 'A' <= c <= 'Z' else 'a space or a new line' if c in ' \r\n' else 'the other places'
            at, stem, wait = go(name), None, name == 'the other places'     # (a command's own label comes next)
        elif label:
            short = label[1][2:] if label[1].startswith('H_') else label[1]
            if wait or not (stem and short.startswith(stem) and len(short) <= len(stem) + 2) and not re.match(r'TWO\d', short):
                at, stem, wait = go(label[1]), short.rstrip('0123456789') or short, False
        if code and kind != 'pad' and address < 16384:
            found[at][1] += len(code)
            owner[address:address + len(code)] = [at] * len(code)
    return found, owner


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('which', choices=['b8s', 'basic', 'lisp'])
    ap.add_argument('--rom', help='the build, from NAME.bin: b8script, basic or lisp unless said')
    ap.add_argument('--clone', help="B8Script's repository, if it is not beside this one")
    ap.add_argument('--top', type=int, default=30, help='how many routines to show')
    ap.add_argument('--lines', type=int, default=0, help='and this many of the busiest instructions')
    ap.add_argument('--listing', action='store_true', help='the whole listing, with steps and times')
    ap.add_argument('--keep', help='write the counts to this file, as JSON')
    ap.add_argument('--kept', help='run nothing: take the counts from this file, which --keep wrote')
    args = ap.parse_args()
    harness_vmh11.build()
    rom = args.rom or {'b8s': 'b8script'}.get(args.which, args.which)
    if args.kept:
        sets = [(name, (c['steps'], c['times'], c['runs'])) for name, c in json.load(open(args.kept)).items()]
    elif args.which == 'b8s':
        import run_b8s
        sets = b8s_sets(rom, run_b8s.find_clone(['--clone', args.clone] if args.clone else []))
    else:
        sets = {'basic': basic_sets, 'lisp': lisp_sets}[args.which](rom)
    built = json.load(open(places.rom(rom + '.json')))
    starts, owner = routines(built['listing'])
    if args.keep:
        json.dump({name: dict(steps=c[0], times=c[1], runs=c[2]) for name, c in sets}, open(args.keep, 'w'))

    totals = [sum(c[0]) for name, c in sets]
    by = [[0] * len(starts) for _ in sets]
    for i, (name, (steps, times, runs)) in enumerate(sets):
        for a in range(16384):
            by[i][owner[a]] += steps[a]
    size = [length for name, length in starts]
    order = sorted(range(len(starts)), key=lambda r: -sum(b[r] / t for b, t in zip(by, totals)))
    print(f'{rom}.bin: ' + ', '.join(f'{name} {t / 1e6:,.1f} M steps in {c[2]} runs' for (name, c), t in zip(sets, totals)))
    print()
    print('| Routine | Bytes | ' + ' | '.join(name[0].upper() + name[1:] for name, c in sets) + ' |')
    print('|---|---|' + '---|' * len(sets))
    for r in order[:args.top]:
        print(f'| `{starts[r][0]}` | {size[r]} | ' + ' | '.join(f'{b[r] / t * 100:.1f}%' for b, t in zip(by, totals)) + ' |')
    rest = order[args.top:]
    print(f'| The other {len(rest)} | {sum(size[r] for r in rest)} | '
          + ' | '.join(f'{sum(b[r] for r in rest) / t * 100:.1f}%' for b, t in zip(by, totals)) + ' |')

    lines = {}
    for address, code, text, kind in built['listing']:
        if code and address < 16384:
            lines[address] = text.strip()
    if args.lines:
        print()
        share = {a: sum(c[0][a] / t for (name, c), t in zip(sets, totals)) for a in lines}
        for a in sorted(share, key=lambda a: -share[a])[:args.lines]:
            print(f'{a:04X}  ' + '  '.join(f'{c[0][a] / t * 100:5.2f}%' for (name, c), t in zip(sets, totals))
                  + f'  {starts[owner[a]][0]:10s} {lines[a]}')
    if args.listing:
        print()
        for address, code, text, kind in built['listing']:
            if code and address < 16384:
                print(f'{address:04X} ' + ' '.join(f'{c[0][address]:12,d} {c[1][address]:11,d}' for name, c in sets) + '  ' + text)
            else:
                print(' ' * (5 + 25 * len(sets)) + ' ' + text)


if __name__ == '__main__':
    main()
