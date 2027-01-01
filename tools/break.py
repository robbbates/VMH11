#!/usr/bin/env python3
"""Break the board in every way there is, one at a time, and see what each one looks like.

    python3 tools/break.py out.json                 all of them, up the ladder of docs/power-up.md
    python3 tools/break.py out.json --only join     one kind: good stuck cut join gone swap header
    python3 tools/break.py out.json --again OLD.JSON --from 2       after a change to the test ROM: only what got that far last time
    python3 tools/break.py out.json --free          only the free runs: a minute. What they do not find is marked "later"
    python3 tools/break.py out.json --all-in        with all 11 chips in from the start, and only the test ROM

Each fault goes up the ladder as Robb would, and stops at the first step that looks wrong:

    1a  ROM bank 31, with PCL PCH SEQ CTL and the ROM           how often each line rises
    1b  ROM bank 30, with the same                              the same
    1c  ROM bank 31, and MARL MARH                              the same
    1d  ROM bank 29, with those seven                           the same
    2   ROM bank 28, and ALUL ALUH and the UART. No RAM          what the terminal shows, and where PC is
    3   everything                                              the same. (Steps 3, 4 and 5 are one run)
    5   the menu's k and f: a key, and a line of text pasted    the same
    off every toggle off: ROM bank 0, B8Script, and its prompt      what the terminal shows
    7   the header: something is put on J4 when all of that is good. 2 and then 3 to 5 again

The faults:
    stuck   every wire, low and high
    cut     every leg of every chip that is on a wire. What floats reads 0, and then again 1
    join    every two pins that are side by side, and every two pads of a PLCC socket or of J4 that are 2.54 mm apart,
            unless they are on the same wire. Where both drive, low wins. Then again: high wins
    gone    every chip, left out
    swap    every two GALs in each other's sockets
    header  JP3 fitted; and a chip on J4 that keeps hold of the bus, in three ways

tools/faults.py makes the tables of docs/faults.md out of the answers. One process for each processor, about ten minutes on four.
"""
import argparse
import itertools
import json
import multiprocessing
import os

import bench
import kicad_design
import pads
from bench import LEGS, NAME, NODES, NUMBER, REFS, words

FREE = ('U1', 'U2', 'U3', 'U4', 'U9')
GALS = REFS[:8]
WIRES = [w for w in NODES if w not in ('GND', 'VCC', 'NC')]
SAID = 'good. \r\nAll good\r\n'
# The ROM banks here are those of power-up.bin, the flash image for a new board
CLEAN = '\x1bc'                            # every ROM bank begins with a clean screen: banks/shared/clean.asm
RUNS = [('1a', 31, FREE, 1 << 16), ('1b', 30, FREE, 1 << 15), ('1c', 31, FREE + ('U7', 'U8'), 1 << 17),
        ('1d', 29, FREE + ('U7', 'U8'), 1 << 16)]                       # the free runs: how
                                                                        # many steps are looked at is enough for the slowest line to rise
GIVEUP = 20_000
SKIP = {'1a': 100, '1b': 100, '1c': 100, '1d': 70_000}                # (a program that got lost in 1d may have to go round the ROM bank once, before it stands where it will)
PASTE = b'The quick brown fox jumps over the lazy dog, z'
KEYS = b'\xfdkA\x1b\xfdf\xfe' + PASTE + b'.'                  # FD: wait for the menu's "> ". FE is a pause
STEP2 = '\r\n\nVMH11 test ROM\r\n2 Good so far, with no RAM\r\n3 No RAM. Right for step 2. If U10 is in: pins 22 24 29 30\r\nUUUU'    # what step 2 has to show


def faults():
    """[(kind, a short name, what to tell the bench)]"""
    out = [('good', f'good, open reads {f}', dict(float=f)) for f in '01k']
    out += [('stuck', f'{w} {level}', dict(stuck=[(w, level)])) for w in WIRES for level in (0, 1)]
    legs = sorted((leg for leg, w in LEGS.items() if w in WIRES and leg[0] != 'J4'), key=lambda leg: (REFS.index(leg[0]), leg[1]))
    out += [('cut', f'{ref}.{pin} {level}', dict(cut=[f'{ref}.{pin}'], float=str(level))) for ref, pin in legs for level in (0, 1)]
    for ref in REFS + ['J4']:
        for a, b in side_by_side(ref):
            wires = LEGS[ref, a], LEGS[ref, b]
            if wires[0] == wires[1] or 'NC' in wires or set(wires) == {'GND', 'VCC'}:
                continue
            for fight in (0, 1):
                out.append(('join', f'{ref}.{a}-{b} {fight}', dict(join=[(f'{ref}.{a}', f'{ref}.{b}')], fight=fight)))
    out += [('gone', ref, dict(gone=[ref])) for ref in REFS]
    out += [('swap', f'{a} {b}', dict(swap=[(a, b)])) for a, b in itertools.combinations(GALS, 2)]
    out += [('header', 'JP3 0', dict(join=[('U11.16', 'J4.12')]))]
    out += [('header', f'guest{way} {fight}', dict(guest=f'{way}:A5', fight=fight)) for way in (1, 2, 3) for fight in (0, 1)]
    return out


def side_by_side(ref):
    """The pins that can be joined: next to each other on the chip, or, where the pads stand otherwise, next to each other there."""
    pins, last = {pin for r, pin in LEGS if r == ref}, max(pin for r, pin in LEGS if r == ref)
    around = {24: {12}, 32: {16} if ref == 'U10' else {4, 13, 20, 29}, 44: {6, 17, 28, 39}, 20: set(range(20))}[last]     # these and the next are not on the same side
    return sorted({(a, a + 1) for a in pins if a + 1 in pins and a not in around} | set(pads.neighbours(ref)))


def rates(result, window):
    """{line: how many steps to one rise, or 'low' or 'high'} from a free run."""
    out = {}
    for name in NODES:
        n = NUMBER[name]
        rises, level = result['rises'][n], result['levels'][n]
        out[name] = round(window / rises, 1) if level == 2 else ['low', 'high'][level]
    return out


def differs(a, b):
    """Would he see it? A line that moves and one that doesn't, or one that is a twentieth faster."""
    return a != b if isinstance(a, str) or isinstance(b, str) else abs(a - b) > b / 20


worker = None


def start(flash):
    global worker
    worker = bench.Bench(flash)


def run(what, without=(), **more):
    what = dict(what)
    gone = set(what.pop('gone', ())) | set(without)
    return worker.ask(words(gone=sorted(gone), **{'float': 'k', **what}, **more))


def text(r):
    return {k: r[k] for k in ('why', 'steps', 'low', 'high', 'fights')} | {'said': r['said'][-3000:], 'first': r['said'][:400]}


def climb(job):
    """One fault, up the ladder. Returns it with what each step showed."""
    kind, name, what, all_in, free, right = job
    out = dict(kind=kind, name=name, steps={})
    if free and kind == 'header':
        return dict(out, at='later')
    if not all_in and kind != 'header':
        for step, bank, chips, window in RUNS:
            got = rates(run(what, [r for r in REFS if r not in chips], bank=bank, count=window, skip=SKIP[step], giveup=GIVEUP), window)
            seen = {k: v for k, v in got.items() if differs(v, right[step][what.get('float', 'k')][k])}
            looked = sorted(k for k in seen if k in LINES[step])
            if step == '1a' and not looked:                             # and he presses the button: PC0 has to stop
                held = dict(what, stuck=[*what.get('stuck', ()), *([] if ('RST', 1) in what.get('stuck', ()) else [('RST', 0)])])
                if not isinstance(rates(run(held, [r for r in REFS if r not in chips], bank=bank, count=4000, skip=100), 4000)['PC0'], str):
                    looked, seen = ['the button'], {'the button': 'nothing'}
            out['steps'][step] = {k: seen[k] for k in looked}
            if looked:
                out['at'] = step
                return out
        if free:
            return dict(out, at='later')
        r = run(what, ['U10'], bank=28, steps=1_500_000, quiet=150_000, dead=400_000, giveup=GIVEUP, most=2500, until=STEP2.encode().hex())
        out['steps']['2'] = text(r)
        if r['why'] != 'until':
            out['at'] = '2'
            return out
    r = run(what, bank=28, steps=26_000_000, quiet=2_600_000, dead=5_000_000, giveup=GIVEUP, most=2500, until=b'z.'.hex(), keys=KEYS.hex())
    ran, _, typed = r['said'].partition(SAID)
    out['at'] = '3' if not _ or ran.count('\n') != 7 or 'UUU\r\n\nVMH11' not in ran or 'Note' in ran \
        else 'none' if 'A41 ' in typed and typed.endswith(PASTE.decode() + '.') else '5'      # (and no line of it is missing)
    out['steps']['3'] = text(r)
    if out['at'] == 'none' and kind != 'header':                      # all of that had three toggles on: is a line of theirs always high?
        r = run(what, bank=0, steps=3_000_000, quiet=1_000_000, dead=1_000_000, giveup=GIVEUP, most=2500, until=b'>'.hex())
        out['steps']['off'] = text(r)
        if r['said'] != CLEAN + '>':
            out['at'] = 'off'
    return out


# What he looks at in a free run: the wires that a chip which is in, or the clock, or a toggle drives.
def driven(chips):
    from_outside = {'CLKD', 'RST', 'BANK0', 'BANK1', 'BANK2', 'BANK3', 'BANK4'} | {f'D{i}' for i in range(8)}
    return from_outside | {w for ref, c in zip(REFS, bench.CHIP_LIST) if ref in chips for w in (c.wire[o[0]] for o in c.outputs) if w in WIRES}


# (PLCC-32: pins 5 to 13, 14 to 20, 21 to 29 and 30 to 4 are the four sides)
LINES = {step: driven(chips) for step, _, chips, _ in RUNS}

if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('out')
    ap.add_argument('--only', action='append')
    ap.add_argument('--all-in', action='store_true')
    ap.add_argument('--free', action='store_true')
    ap.add_argument('--again', metavar='OLD.JSON', help='only those that got past step 1 last time: a change to the test ROM can change no others')
    ap.add_argument('--from', dest='since', default='2', help='with --again: only those that got as far as this step. 1b: a change to ROM bank 30')
    ap.add_argument('--flash', default=bench.FLASH)
    args = ap.parse_args()
    start(args.flash)
    right = {step: {f: rates(run(dict(float=f), [r for r in REFS if r not in chips], bank=bank, count=window, skip=SKIP[step]), window) for f in '01k'}
             for step, bank, chips, window in RUNS}
    jobs = [(*f, args.all_in, args.free, right) for f in faults() if not args.only or f[0] in args.only]
    kept = {}
    if args.again:
        kept = {(f['kind'], f['name']): f for f in json.load(open(args.again))['faults'] if (list(LINES) + ['2', '3', '5', 'off', 'none']).index(f['at']) < (list(LINES) + ['2', '3', '5', 'off', 'none']).index(args.since)}
    todo = [j for j in jobs if j[:2] not in kept]
    with multiprocessing.Pool(os.cpu_count(), start, (args.flash,)) as pool:
        for f in pool.imap_unordered(climb, todo):
            kept[f['kind'], f['name']] = f
            if len(kept) % 200 == 0:
                print(len(kept), 'of', len(jobs), flush=True)
    done = [kept[j[:2]] for j in jobs]
    with open(args.out, 'w') as f:
        json.dump(dict(right=right, faults=done), f)
    count = {}
    for d in done:
        count.setdefault(d['kind'], {}).setdefault(d.get('at'), []).append(d['name'])
    for kind, at in count.items():
        print(f'{kind:6}', sum(map(len, at.values())), ' '.join(f'{k}: {len(v)}' for k, v in sorted(at.items())))
