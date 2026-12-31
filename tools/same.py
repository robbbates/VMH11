#!/usr/bin/env python3
"""Is a ROM's every answer the same as it was? Random programs on the ROMs of two commits.

    python3 tools/same.py --old main                # all three languages, against the ROMs of main
    python3 tools/same.py --old main b8s -n 20000   # B8Script alone, 20,000 programs for each build
    python3 tools/same.py --old main basic --seed 7
    python3 tools/same.py --old main lisp

The other tests hold each ROM against a reference written apart from it. This one holds a ROM
against itself as it was, on thousands of programs that nobody wrote: for a change that is
meant to make the code faster or smaller and nothing else. It builds the old ROMs from the
old commit's own sources, with that commit's own assembler, in build/old, and runs them on
that commit's own model of the machine: so it holds across a change to the machine too.

B8Script: random programs, on all four builds. Most have faults in them, and many are made to
stand at the edges of the two stacks, so that every check is met from both sides. What is
printed must be the same byte for byte, the error report too, and the run must end the same way.

BASIC: the random expressions and programs of tools/test_basic_core.py, and with them lines that
are faulty, deep in brackets, or long. What comes back must be the same byte for byte.

Lisp: sessions of nonsense, a dozen or more things typed one after the other. Most of them go wrong somewhere, so
that every error is met in every place it can come from.

It also says how many steps each ROM took over all of it.
"""
import argparse
import multiprocessing
import os
import random
import shutil
import subprocess
import sys
from multiprocessing.pool import ThreadPool

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import harness_vmh11                                      # noqa: E402
import places                                             # noqa: E402

ROOT = harness_vmh11.ROOT
OLD = os.path.join(ROOT, 'build', 'old')


def build_old(rev):
    """The old commit's ROMs and assembler, built where they do no harm, and its model of the
    machine: the old ROMs run on the machine they were written for (tools/harness_vmh11.py, model_for)."""
    shutil.rmtree(OLD, ignore_errors=True)
    os.makedirs(OLD)
    paths = ['rom', 'banks', 'tools', 'gal/steps.txt']            # (all of tools: what builds the ROMs takes in more of them every month)
    there = subprocess.run(['git', '-C', ROOT, 'ls-tree', '--name-only', rev] + paths, capture_output=True, check=True, text=True).stdout.split()
    tar = subprocess.run(['git', '-C', ROOT, 'archive', rev] + there, capture_output=True, check=True).stdout
    subprocess.run(['tar', '-x', '-C', OLD], input=tar, check=True)
    subprocess.run(['sh', os.path.join(OLD, 'tools', 'build_roms.sh')], check=True, capture_output=True)
    if 'gal/steps.txt' in there:                                # (the last two are from revision 5 on)
        subprocess.run([sys.executable, os.path.join(OLD, 'tools', 'steps.py'), 'model'], check=True)
    subprocess.run(['cc', '-O2', '-o', os.path.join(OLD, 'model'), os.path.join(OLD, 'tools', 'model.c')], check=True)


def old(name):
    if os.path.isdir(os.path.join(OLD, 'rom')):                 # before 29 December 2026 all the ROMs were in rom/
        return os.path.join(OLD, 'rom', name)
    return os.path.join(OLD, 'banks', *places.FOLDERS[name.split('-')[0]].split('/'), name)   # (b8script-plain is one of b8script's builds)


# ---------------------------------------------------------------------------- B8Script
# A program may read any address, and what the interpreter keeps in its own RAM (the table of
# handlers, return addresses, what a command left above the top of a stack) is not the same from
# one build to the next. So these programs read and store only where a program has a right to:
# the variables, the heap, the line buffer and their own text.
EVERY = '!"#$%&\'()*+,-./:;<=>?@[\\]^_`{|}~AZaz09 \r\n\x80\xfe\x00'


def b8s_edges():
    """Every command with the data stack empty, nearly empty, nearly full and full, and the
    same for the return stack: the checks met from both sides."""
    out = []
    for c in EVERY:
        for depth in (0, 1, 2, 3, 62, 63, 64, 65):
            for more in ('', ' ', '+', '1', 'x', ';', 'A', '"a"', '(', ')', '\\', ']', '#', '{', '}'):
                out.append(('[A 1] ' + '1 ' * depth + c + more, ''))
        for nest in (0, 1, 94, 95, 96, 97):
            for more in ('', ' ', ')', '0)', ']', 'A', '(', '1(', '}', '{', '\\', '1\\'):
                out.append(('[A 1] ' + '1(' * nest + c + more, ''))
    for a in 'xA':                                      # a letter and what follows it, at every edge
        for b in '@!^ ;#+':
            for depth in (0, 1, 2, 62, 63, 64, 65):
                out.append(('1 ' * depth + a + b + ' # #', ''))
    return [(p.encode('latin-1'), k.encode('latin-1')) for p, k in out]


def b8s_program(r):
    """A short program that is likely to be wrong somewhere, and its keys."""
    def number():
        x = r.random()
        if x < 0.5:
            return str(r.randrange(10))
        if x < 0.8:
            return str(r.randrange(300))
        if x < 0.9:
            return r.choice(['32767', '32768', '65535', '255', '256', '1000', '10000'])
        return str(r.randrange(65536))

    def var():
        return r.choice('xyzab')

    def place():                                        # somewhere a program may store, or may not
        return r.choice([var(), var(), var(), '0_', '2_', '4_', '9000', '20000', '1536', '896', '897', '65280', '65279', '0', '65535'])

    def piece(depth):
        x = r.random()
        if x < 0.22:
            return number() + r.choice([' ', ' ', '', '~', ':', '+', ';', '(', '\r\n', '#', '*', '/'])
        if x < 0.42:
            return r.choice('+-*/&|~=<>:;%+-=<:;%') + r.choice(['', '', ' '])
        if x < 0.56:
            return var() + r.choice(['@', '!', '^', '@', '!', '^', ' @', ' !', ' ^', '@#', ':', '@:', '@+', ',', '.', '', ' '])
        if x < 0.62:
            return place() + r.choice(['!', '.', '^', '`', '`4A6f ', '`4 ', '!', '.'])
        if x < 0.70 and depth:
            body = ''.join(piece(depth - 1) for _ in range(r.randrange(4)))
            return r.choice(['1', '0', '', number(), '']) + '(' + body + r.choice(['0)', '0)', ')', '1\\ 0)', '', '0)(' + number() + ')'])
        if x < 0.76 and depth:
            body = ''.join(piece(depth - 1) for _ in range(r.randrange(4)))
            return '[' + r.choice('ABCABC0123 {5') + body + r.choice([']', ']', ']', '', ')'])
        if x < 0.82:
            return r.choice('ABCABCD') + r.choice(['', ' '])
        if x < 0.86:
            return r.choice(['7{ }', '{ }', '}', ']', '\\', ')', '(', '[', '1\\', '0\\', '1{ };'])
        if x < 0.93:
            text = ''.join(r.choice(['a', 'b', ' ', '/;', '//', '/x', '/y', '/~', '/{', '/}', '/|', '/`', '/A', '\x80', '9'])
                           for _ in range(r.randrange(5)))
            return '"' + text + '"' + r.choice(['$', '$', ';', '', ':$;', ',#', '$'])
        if x < 0.97:
            return r.choice(["'", '#', '#', "65'", '1?;', '2?', '1~?;', '4~?$', '0?'])
        return r.choice(['\x80', '\xfe', '\t', '\r\n', '_', '_;', '?'])

    text = ''
    x = r.random()
    if x < 0.30:                                        # the data stack near full, or just past it
        text += '1 ' * r.choice([60, 61, 62, 63, 63, 64, 64, 64, 65, 65, 66])
    elif x < 0.38:
        text += '[A ' + ''.join(piece(1) for _ in range(r.randrange(3))) + 'A] A '      # the return stack, by a word that calls itself
    elif x < 0.50:                                      # and near full: blocks inside blocks
        text += '1(' * r.choice([30, 60, 93, 94, 95, 95, 96, 96, 96, 97, 97, 98])
    elif x < 0.56:                                      # both
        text += '1(' * r.choice([94, 95, 96]) + '1 ' * r.choice([62, 63, 64])
    elif x < 0.64:                                      # an error event, or an end event
        text += r.choice(['[0 ', '[2 ', '[0 ', '[1 ', '[3 ']) + ''.join(piece(1) for _ in range(r.randrange(4))) + '] '
    for _ in range(r.randrange(1, 14)):
        text += piece(2)
    keys = ''.join(r.choice(['a', 'q', '\r', '\x03', 'yes\r', '7\x08\r']) for _ in range(r.randrange(4)))
    return text.encode('latin-1'), keys.encode('latin-1')


def b8s_one(job):
    try:
        return b8s_pair(*job)
    except RuntimeError as stop:
        if 'a store to the UART' in str(stop):          # A program may put a byte where it likes, by a hex code for one, and this one
            return None                                 # put it on the UART. What comes of that is no fault of the ROM's
        raise


def b8s_pair(build, checked, prog, keys):
    if checked:                                         # An unchecked build goes anywhere when a program is wrong, and where it
        run = harness_vmh11.Run(prog, keys, maxsteps=5_000_000, rom=checked)      # goes depends on where its code lies. So it
        if b'Err ' in run.run() or run.ended == 'budget' or b'[0' in prog:     # gets only what the checks let pass, with
            return None                                                         # no error event to pass it for them
    runs = [harness_vmh11.Run(prog, keys, maxsteps=5_000_000, rom=name) for name in (old(build), build)]
    outs = [(run.run(), run.ended) for run in runs]
    return outs, [run.steps for run in runs]


def b8s(count, seed, builds):
    fails = 0
    programs = b8s_edges() + [b8s_program(random.Random('%d %d' % (seed, i))) for i in range(count)]
    for build, checked in (('b8script', None), ('b8script-checked', None), ('b8script-plain', 'b8script-checked'), ('b8script-editor', 'b8script')):
        if builds and build not in builds:
            continue
        steps = [0, 0]
        differ = ran = 0
        with ThreadPool(os.cpu_count()) as pool:
            results = pool.map(b8s_one, [(build, checked, prog, keys) for prog, keys in programs], chunksize=50)
        for i, ((prog, keys), result) in enumerate(zip(programs, results)):
            if result is None:
                continue
            outs, took = result
            ran += 1
            for n in (0, 1):
                steps[n] += took[n]
            if outs[0] != outs[1]:
                differ += 1
                if differ <= 5:
                    print(f'  DIFFERS {build} {i}: {prog!r} keys {keys!r}\n    was {outs[0][0][-300:]!r} {outs[0][1]}\n    is  {outs[1][0][-300:]!r} {outs[1][1]}')
        fails += differ
        print(f'{build}: {ran} programs, {differ} differ. {steps[0] / 1e6:,.0f} M steps before, {steps[1] / 1e6:,.0f} M now', flush=True)
    return fails


# ---------------------------------------------------------------------------- BASIC
def basic_lines(r):
    """Lines that are deep, long or faulty: what the written tests have least of."""
    lines = ['A=%d:B=%d:C(3)=%d:A$="%s"' % (r.randrange(-300, 300), r.randrange(1, 40), r.randrange(100), r.choice(['', 'X', 'HELLO', '12']))]
    atoms = ['A', 'B', 'C(3)', 'C(B/20)', '7', '1000', '-3', '32767', 'LEN(A$)', 'ABS(A)', 'SGN(B)', 'RND(1)*0', 'ASC("A")', 'VAL("12")',
             'SQR(B)', 'PEEK(0)*0', 'FRE(0)*0', 'A1', 'ZZ']
    for _ in range(r.randrange(3, 9)):
        e = r.choice(atoms)
        for _ in range(r.randrange(0, 9)):
            op = r.choice(['+', '-', '*', '/', ' MOD ', ' AND ', ' OR ', ' XOR ', '=', '<', '>', '<=', '>=', '<>'])
            other = r.choice(atoms)
            e = r.choice(['(%s)%s%s', '%s%s(%s)', '%s%s%s', '%s%s%s', 'NOT %s%s%s', '-(%s%s%s)', '(%s%s%s']) % (e, op, other)
        lines.append(r.choice(['PRINT %s', 'A=%s:PRINT A', 'IF %s THEN PRINT 1 ELSE PRINT 2', 'C(1)=%s:PRINT C(1);', 'PRINT %s,B',
                               'FOR I=1 TO 3:A=A+(%s):NEXT I:PRINT A', 'ON %s GOTO 10,20', 'PRINT STR$(%s)+A$', 'B=%s', 'PRINT %s:PRINT']) % e)
    return ''.join(line + '\r' for line in lines).encode()


def basic(count, seed):
    import harness_basic
    import test_basic_core
    have = test_basic_core.read_have()
    tests = [(name, keys, timed) for name, keys, timed in test_basic_core.random_tests(count, seed, have)]
    tests += [('lines_%d' % i, basic_lines(random.Random('%d lines %d' % (seed, i))), ()) for i in range(count)]
    tests += [(name, test_basic_core.program_keys(name, answers), ()) for name, answers in test_basic_core.PROGRAMS]
    steps = [0, 0]
    differ = 0
    for name, keys, timed in tests:
        outs = []
        for n, rom in enumerate((old('basic'), 'basic')):
            outs.append(harness_basic.run(keys, timed, maxsteps=test_basic_core.PROGRAM_STEPS, rom=rom))
            steps[n] += harness_basic.last['steps']
        if outs[0] != outs[1]:
            differ += 1
            if differ <= 5:
                print(f'  DIFFERS {name}: keys {keys!r}\n    was {outs[0][-200:]!r}\n    is  {outs[1][-200:]!r}')
    print(f'basic: {len(tests)} sessions, {differ} differ. {steps[0] / 1e6:,.0f} M steps before, {steps[1] / 1e6:,.0f} M now', flush=True)
    return differ


# ---------------------------------------------------------------------------- Lisp
LISP_ONE = 'car cdr atom null not number eval length reverse cadr nobody'.split()               # (nobody has no value)
LISP_TWO = 'cons eq = + - * / < > mod rplaca rplacd append equal apply assoc member mapcar'.split()
LISP_FORMS = 'quote progn if and or cond setq define lambda macro let'.split()
LISP_ATOMS = 'x|y|z|a|f|g|h|k|nil|t|0|1|2|5|63|64|-1|300|-32768|"s"|car|+|if|u1|\'x|\'(1 2)|\'(a b . c)|\'(x)|\'5|\'()'.split('|')


def lisp_expression(r, depth):
    e = lambda: lisp_expression(r, depth - 1)
    some = lambda n: ' '.join(e() for _ in range(r.randrange(n)))
    if depth <= 0 or r.random() < .25:
        return r.choice(LISP_ATOMS)
    kind = r.random()
    if kind < .22:
        made = f'({r.choice(LISP_ONE)} {e()})'
    elif kind < .5:
        made = f'({r.choice(LISP_TWO)} {e()} {e()})'
    elif kind < .62:                                    # any function with any number of arguments
        made = f'({r.choice(LISP_ONE + LISP_TWO if kind < .56 else ["x"])} {some(5)})' if r.random() < .5 else f'({r.choice("fghk")} {some(5)})'
    elif kind < .67:
        made = f'(if {e()} {e()} {e()})'
    elif kind < .72:
        made = f'(cond ({e()} {e()}) ({e()}) (t {e()}))'
    elif kind < .77:
        made = f'(let (({r.choice("xyzab")} {e()}) ({r.choice("xyzab")} {e()})) {e()} {e()})'
    elif kind < .81:
        made = f'((lambda ({" ".join(r.sample("xyzabc", r.randrange(5)))}) {e()}) {some(5)})'
    elif kind < .84:
        made = f'((lambda (x{r.choice([" . y", " y . z", ""])}) {e()}) {some(4)})'
    elif kind < .88:
        made = f'(setq {r.choice(["x", "y", "a", "u1", "5", "nil", "(x)"])} {e()})'
    elif kind < .91:
        made = f'({r.choice(["and", "or", "progn"])} {some(4)})'
    elif kind < .93:
        made = f'(print {e()})'
    else:                                               # a special form with anything in it
        made = f'({r.choice(LISP_FORMS)} {some(4)})'
    return made[:-1] + ' . ' + r.choice(['5', 'x', 'nil', '(1)', '"s"']) + ')' if r.random() < .03 else made


def lisp_session(r):
    lines = ['(define (f x y) (cons y x))', '(define (g . a) a)', '(define (h x y z a) (list a z y x))', '(define (k x . y) (cons x y))', '(define x 7)', "(define y '(1 2 3))"]
    for _ in range(12):
        lines.append(lisp_expression(r, r.randrange(1, 5)))
        if r.random() < .1:
            lines.append(f'(define (f x y) {lisp_expression(r, 2)})')
        if r.random() < .1:
            lines += [f'(define m (macro (x y) (list {lisp_expression(r, 1)} x y)))', f'(m {lisp_expression(r, 1)} {lisp_expression(r, 1)})']
        if r.random() < .08:
            lines.append(f'(pp {r.choice("fghxymk")})')
    return ''.join(line + '\r' for line in lines).encode()


def lisp_one(keys):
    import harness_lisp
    outs, steps = [], []
    for rom in (old('lisp'), 'lisp'):
        said = harness_lisp.run(keys, maxsteps=40_000_000, rom=rom)
        outs.append((said, harness_lisp.last['ended']))
        steps.append(harness_lisp.last['steps'])
    if outs[0][1] == outs[1][1] == 'budget':            # both print a ring for ever, or call for ever: the faster one has come further
        n = min(len(said) for said, _ in outs)
        outs = [(said[:n], ended) for said, ended in outs]
        steps = [0, 0]
    return outs, steps


def lisp(count, seed):
    tests = [lisp_session(random.Random('%d lisp %d' % (seed, i))) for i in range(count)]
    steps = [0, 0]
    differ = 0
    with multiprocessing.Pool() as pool:
        for keys, (outs, took) in zip(tests, pool.imap(lisp_one, tests, chunksize=4)):
            steps = [a + b for a, b in zip(steps, took)]
            if outs[0] != outs[1]:
                differ += 1
                if differ <= 5:
                    at = next((i for i, (a, b) in enumerate(zip(outs[0][0], outs[1][0])) if a != b), 0)
                    print(f'  DIFFERS: keys {keys!r}\n    was {outs[0][0][max(at - 200, 0):at + 80]!r} {outs[0][1]}\n    is  {outs[1][0][max(at - 200, 0):at + 80]!r} {outs[1][1]}')
    print(f'lisp: {len(tests)} sessions, {differ} differ. {steps[0] / 1e6:,.0f} M steps before, {steps[1] / 1e6:,.0f} M now', flush=True)
    return differ


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('which', nargs='*', choices=['b8s', 'basic', 'lisp', []], help='all three unless said')
    ap.add_argument('--old', required=True, help='the commit whose ROMs are the measure: a branch, a tag or a hash')
    ap.add_argument('-n', type=int, default=3000, help='how many random programs for each build (BASIC: a tenth as many of each kind. Lisp: a tenth as many)')
    ap.add_argument('--seed', type=int, default=1)
    ap.add_argument('--build', action='append', help='B8Script: only this build (b8script, b8script-plain, ...). May be said again')
    ap.add_argument('--keep', action='store_true', help='build/old is there from the last time: do not build it again')
    args = ap.parse_args()
    harness_vmh11.build()
    if not args.keep:
        build_old(args.old)
    fails = 0
    if 'b8s' in args.which or not args.which:
        fails += b8s(args.n, args.seed, args.build)
    if 'basic' in args.which or not args.which:
        fails += basic(max(args.n // 10, 1), args.seed)
    if 'lisp' in args.which or not args.which:
        fails += lisp(max(args.n // 10, 1), args.seed)
    print('SAME' if not fails else f'{fails} DIFFER')
    sys.exit(1 if fails else 0)


if __name__ == '__main__':
    main()
