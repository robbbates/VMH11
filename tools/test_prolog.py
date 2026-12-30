#!/usr/bin/env python3
"""Prolog in ROM bank 6 against GNU Prolog: the same questions, and the same answers in the same order, to the letter.

    python3 tools/test_prolog.py                everything: about a minute
    python3 tools/test_prolog.py terms sums     only these groups. --list names them
    python3 tools/test_prolog.py --random 500   more random ones than usual. --seed N: others
    python3 tools/test_prolog.py -v             show every question

It needs the program gprolog (apt-get install gprolog), which is not in this repository.

tools/prolog_questions.py has the questions, in groups. Both systems read a file in which each is a directive that writes the values of its variables for every answer, or what was thrown.
Ours reads it from an SD card, in the model of the machine. Where ours differs on purpose the question has what we expect behind it, and why."""
import concurrent.futures
import os
import random
import re
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import card                                             # noqa: E402
import harness_prolog                                   # noqa: E402
from prolog_questions import GROUPS, RANDOM             # noqa: E402



def variables(question):
    """The names of its variables, in order. (What is in quotes, or a character's number, has none)"""
    bare = re.sub(r"0'(\\.|''|.)|'(?:[^'\\]|\\.|'')*'|\"(?:[^\"\\]|\\.|\"\")*\"", ' ', question)
    return list(dict.fromkeys(re.findall(r'(?<![A-Za-z0-9_])([A-Z][A-Za-z0-9_]*)', bare)))


PLAIN = """
plain__(X) :- ( var(X) ; atomic(X) ), !, writeq(X).
plain__([X|Y]) :- !, write('['), plain__(X), write('|'), plain__(Y), write(']').
plain__(X) :- X =.. [F|A], writeq(F), args__(A, '(').
args__([], _) :- write(')').
args__([X|Y], B) :- write(B), plain__(X), args__(Y, ',').
"""
# what READ writes a term back with: f(a,b) for everything, and [a|b] for every pair


def the_file(program, questions):
    out = [PLAIN, program]
    for i, q in enumerate(questions):
        q = q.split(' ==> ')[0].split('%%')[0].strip().rstrip('.')
        names = '[' + ','.join(variables(q)) + ']'
        out.append(f':- nl, write(\'#{i}\'), nl.')
        if q.startswith('READ '):                       # only a term that is read, and written back
            out.append(f':- X__ = ({q[5:]}\n), writeq(X__), nl, plain__(X__), nl.')
        else:
            out.append(f':- catch(forall(({q}\n), (writeq({names}), nl)), B__, (B__ = error(E__, _) -> writeq(E__), nl ; writeq(B__), nl)).')
    out.append(":- nl, write('#end'), nl.")
    return '\n'.join(out) + '\n'


def answers(text, how_many):
    """{number: what was written after that question's #}, with every name that a system makes up for a variable as _."""
    parts = re.split(r'(?m)^#(\d+|end)$', text)
    out = {}
    for number, said in zip(parts[1::2], parts[2::2]):
        lines = [line for line in said.strip().split('\n')]
        lines = ['SYNTAX' if re.search(r'error:.*syntax error|^line \d+: .*(expected|closed|missing|too large)', line) else line for line in lines]
        lines = [line for line in lines if not re.search(r'warning:|^\s*$|^\t', line)]
        lines = [line for i, line in enumerate(lines) if line != 'SYNTAX' or lines[i - 1:i] != ['SYNTAX']]      # (a system may stumble twice over the same text)
        out[number] = re.sub(r'(?<![A-Za-z0-9_])_[A-Z0-9][A-Za-z0-9]*', '_', '\n'.join(lines))
    return out


# GNU Prolog compiles what it consults, and does not do the directives in it. So it gets this program, which reads the questions one after the other
DRIVER = """
go_ :- open('q.pl', read, S), repeat, one_(S), !, halt.
one_(S) :- catch(read(S, T), _, (write('SYNTAX'), nl, fail)), do_(T).
do_(end_of_file) :- !.
do_((:- G)) :- !, ( catch(G, _, (write('NOT CALLED'), nl)) -> fail ; fail ).
do_((A --> B)) :- !, expand_term((A --> B), C), assertz(C), fail.
do_(C) :- assertz(C), fail.
"""


def gnu(text):
    with tempfile.TemporaryDirectory() as d:
        open(os.path.join(d, 'q.pl'), 'w').write(text)
        open(os.path.join(d, 'driver.pl'), 'w').write(DRIVER)
        p = subprocess.run(['gprolog', '--quiet', '--consult-file', 'driver.pl', '--entry-goal', 'go_'], cwd=d, input=b'', capture_output=True, timeout=60)
        return p.stdout.decode('latin-1')


def ours(text, maxsteps=1_500_000_000):
    with tempfile.TemporaryDirectory() as d:
        open(os.path.join(d, 'Q.PL'), 'w').write(text)
        img = os.path.join(d, 'card.img')
        subprocess.run([sys.executable, os.path.join(os.path.dirname(card.__file__), 'card.py'), 'make', img, d], capture_output=True, check=True)
        said = harness_prolog.run(b'[q].\r', maxsteps=maxsteps, card=img)
        return said.decode('latin-1').replace('\r', ''), dict(harness_prolog.last)


def run(name, program, questions, verbose=False):
    """How many are right, and the lines to print."""
    text = the_file(program, questions)
    try:
        said, last = ours(text)
    except Exception as e:
        return name, 0, len(questions), [f'!! {e}']
    theirs, mine = answers(gnu(text), len(questions)), answers(said, len(questions))
    good, out = 0, []
    for i, q in enumerate(questions):
        want = theirs.get(str(i), '(GNU Prolog did not come to it)')
        if ' ==> ' in q:
            want = q.split(' ==> ')[1].split('%%')[0].strip().replace(r'\n', '\n')
        got = mine.get(str(i), '(ours did not come to it)')
        good += got == want
        if got != want or verbose:
            out.append(f'{"  " if got == want else "* "}{q}\n      ours: {got!r}' + ('' if got == want else f'\n      want: {want!r}'))
    if '#end' not in said:
        out.append(f'!! it stopped: {last["ended"]}, {last["steps"]:,} steps: ...{said[-200:]!r}')
    return name, good, len(questions), out


def main():
    args = sys.argv[1:]
    take = lambda flag, default: int(args.pop(args.index(flag) + 1)) if flag in args else default
    many, seed = take('--random', 60), take('--seed', 1)
    verbose = '-v' in args
    wanted = [a for a in args if not a.startswith('-')]
    for name, make in RANDOM.items():
        rnd = random.Random(f'{seed} {name}')
        for part in range(0, many, 150):                # (a file of 150 at most)
            GROUPS[name + (str(part // 150) if part else '')] = '', [make(rnd) for _ in range(min(150, many - part))]
    if '--list' in args:
        print('\n'.join(f'{name:12} {len(q)}' for name, (_, q) in GROUPS.items()))
        return
    jobs = [(name, *GROUPS[name], verbose) for name in GROUPS if not wanted or name in wanted]
    right = all_ = 0
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        for name, good, n, out in pool.map(lambda job: run(*job), jobs):
            print(f'{name:12} {good} of {n}' + ('' if good == n else '   <<<'), *out, sep='\n' if out else '', flush=True)
            right += good
            all_ += n
    print(f'{right} of {all_} are as they should be')
    sys.exit(right != all_)


if __name__ == '__main__':
    main()
