#!/usr/bin/env python3
"""Prolog in ROM bank 6 as a person uses it: the programs on the card with what one asks them, the dialogue, trace, files, Ctrl-C, and memory that runs full.

    python3 tools/test_prolog_dialogue.py               everything: 25 seconds
    python3 tools/test_prolog_dialogue.py ZEBRA trace   only these
    python3 tools/test_prolog_dialogue.py -v ELIZA      and show all that was on the screen
    python3 tools/test_prolog_dialogue.py manual        the dialogues in docs/prolog.md, letter by letter

Each session is typed at the machine's model. What it has to say is a list of texts, which have to come on the screen in this order. tools/test_prolog.py has the rest: it
asks the same questions of GNU Prolog."""
import concurrent.futures
import os
import re
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import harness_prolog                                   # noqa: E402
import places                                           # noqa: E402

PROGRAMS = places.programs('prolog')

# name: what is typed, a line each, and what has to come. A program's name in capitals is a file on the card, and it is read first
SESSIONS = {
    'FAMILY': (['grandparent(anna, Who).', ';;', 'ancestor(X, eva).', ';;;', 'findall(X, ancestor(X, hugo), L).'],
               ['Who = greta ;', 'Who = eva ;', 'Who = finn', 'X = dora ;', 'X = anna ;', 'X = carl', 'L = [greta,bert,anna,carl]']),
    'MAP': (['map(M).', 'map([be - red, fr - yellow|Rest]).'], ['M = [be-green,fr-red,de-blue,lu-yellow,nl-red,ch-green,it-blue,at-red]', 'Rest = [de-green,']),
    'ZEBRA': (['zebra(Who).', 'water(Who).', 'houses(H), member(house(red, W, _, _, _), H).'], ['Who = japanese', 'Who = norwegian', 'W = english']),
    'QUEENS': (['queens(8, Q).', '', 'show(8).', 'findall(Q, queens(6, Q), L).'],
               ['Q = [4,2,7,3,6,8,5,1]', ' . . . Q . . . .', ' Q . . . . . . .', 'L = [[5,3,1,6,4,2],[4,1,5,2,6,3],[3,6,2,5,1,4],[2,4,6,1,3,5]]']),
    'HANOI': (['hanoi(3).', 'moves(4, left, right, middle, L), length(L, N).', 'moves(8, a, b, c, L), length(L, N).'],
              ['left to right\nleft to middle\nright to middle\nleft to right\nmiddle to left\nmiddle to right\nleft to right\n', 'N = 15', 'N = 255']),
    'FARMER': (['go.', 'plan(P), length(P, N).', ';', 'bad(state(l, r, r, l)).'], ['with goat', 'with nobody', 'with wolf', 'with goat', 'with cabbage', 'with nobody', 'with goat', 'N = 7 ;', 'cabbage,goat,wolf', 'true']),
    'LETTERS': (['send(L).', 'go.', 'two(T, W, O, F, U, R).'], ['L = [9,5,6,7,1,0,8,2]', '= 10652', 'T = 7,\nW = 3,\nO = 4,\nF = 1,\nU = 6,\nR = 8']),
    'TONGUE': (['translate([duri, kesa, miron], E).', 'translate(X, [the, child, sees, the, fox]).', 'translate(X, E).', ';;;;;;;'],
               ['E = [the,fox,follows,the,child]', 'X = [neva,miro,kesan]', 'E = [the,fox,sees,the,fox] ;', 'E = [the,child,follows,the,child]']),
    'SORTS': (['quick([3, 1, 4, 1, 5, 9, 2, 6], L).', 'tree([banana, cherry, apple], L).', 'insertion([3, 1, 2], L).', 'slow([4, 2, 3, 1], L).'],
              ['L = [1,1,2,3,4,5,6,9]', 'L = [apple,banana,cherry]', 'L = [1,2,3]', 'L = [1,2,3,4]']),
    'NUMBERS': (['primes(100, L).', 'factors(5040, L).', 'fib(40, F).', 'hail(27, L), length(L, N).', 'greatest(84, 36, G).'], ['[2,3,5,7,11,13,', ',89,97]', 'L = [2,2,2,2,3,3,5,7]', 'F = 102334155', 'N = 112', 'G = 12']),
    'DERIV': (['slope(x^3 + 2*x + 1, S).', 'slope(sin(x)*x, S).', 'slope(x^2, S), at(S, 5, V).'], ['S = 3*x^2+2', 'S = cos(x)*x+sin(x)', 'V = 10']),
    'TRAINS': (['best(delft, bern, W, Km).', 'setof(T, K ^ line(paris, T, K), L).'], ['W = [delft,cologne,basel,bern],\nKm = 860', 'L = [basel,brussels,lyon]']),
    'KNIGHT': (['tour(5).', 'findall(S, jump(1/1, S, 8), L).'], ['  1 10 21 16  7\n 20 15  8 11 22\n  9  2 23  6 17\n 14 19  4 25 12\n  3 24 13 18  5\n', 'L = [2/3,3/2]']),
    'JUGS': (['go(4).', 'measure(1, P), length(P, N).'], ['fill the big one\npour the big one into the small one\nempty the small one\npour the big one into the small one\nfill the big one\npour the big one into the small one\ntrue', 'N = 4']),
    'ELIZA': (['eliza.', 'I am sad because my dog left me.', 'you are a computer', '', 'bye', 'X = 1.'],
              ['How are you today?', 'How long have you been sad because your dog left you ?', 'What makes you think i am a computer ?', 'I am listening .', 'Goodbye', 'true', 'X = 1']),
    'CALC': (['calc("2 + 3 * (4 - 1)", V).', 'tree("2+3*4", T).', 'roman(N, "MCMLXXVII").', 'calc("9-3-2", V).'], ['V = 11', 'T = 2+3*4', 'N = 1977', 'V = 4']),
    'EXPERT': (['go.', 'no.', 'no.', 'why.', 'no.', 'yes.', 'perhaps.', 'yes.', 'yes.', 'how(penguin).'],
               ['It has fur?', 'It has claws?', 'Because I want to know if it is this: hunter', 'It can swim?', 'Say yes. or no. or why.', 'It is the penguin.', 'bird follows from [has(feathers)]', 'can(swim): you told me.']),
    'ADVENT': (['start.', 'take(lamp).', 'take(rope).', 'go(north).', 'go(east).', 'go(down).', 'light(lamp).', 'go(east).', 'take(key).', 'unlock(tower).', 'go(up).', 'take(crown).', 'go(west).', 'go(south).'],
               ['There is a rope here.', 'You have the rope.', 'yard with a well', 'The door of the tower is locked.', 'It is too dark', 'The lamp burns.', 'a key here', 'The lock turns.', 'You have the crown.', 'You have won!']),
    'TICTAC': (['play.', '1.', '1.', '2.', '7.', '6.', '9.', 'best(o, [x,2,x, 4,o,6, 7,8,9], M, V).'], ['I take 5', 'That one is not free.', 'I take 3', 'I take 4', 'I take 8', 'A draw.', 'M = 2,\nV = 0']),
    'META': (['solve(mortal(X)).', ';', 'proof(mortal(X), P), show(P).', '', 'findall(X, deep(3, nat(X)), L).'], ['X = socrates ;\nX = plato', '      greek(socrates), a fact\n', 'L = [0,s(0),s(s(0))]']),
    'GUESS': (['play.', 'no.', 'no.', 'no.', 'cat.', "'Does it say meow?'.", 'play.', 'no.', 'no.', 'yes.', 'yes.', "save('GUESS2.PL').", '[guess2].', 'listing(tree).'],
              ['Is it this: dog?', 'Thank you.', 'Does it say meow?', 'Is it this: cat?', 'I thought so.', "ask('Does it say meow?',cat,dog)))).\n"]),
    'dialogue': (['X = 1, Y = f(X, Z).', 'member(X, [a, b, c]).', ';;', 'member(X, [a, b, c]).', '', 'fail.', '\\+ fail.', 'X = "ab", Y = \'A b\'.', 'foo(1).', 'X is a + 1.', 'X is 1 / 0.', 'X is Y + 1.',
                  'X = [a|.', 'write(hello).', 'nl.', 'append(X, [c], [a,',
                  'b, c]).'],
                 ['X = 1,\nY = f(1,_', 'X = a ;\nX = b ;\nX = c.', 'X = a', 'false.', 'true.', "X = [97,98],\nY = 'A b'", 'there is no procedure foo/1', 'a/0 is no evaluable', 'evaluation_error(zero_divisor)', 'a variable has no value',
                  'something is missing', 'hello\ntrue', '|  ', 'X = [a,b]']),
    'user': (['[user].', 'likes(ann, tea).', 'likes(bob, X) :- likes(ann, X).', 'end_of_file.', 'likes(bob, W).', 'listing(likes).', 'assertz(likes(eve, milk)).', "save('T.PL').", 'retractall(likes(_, _)).', '[t].', 'findall(A-B, likes(A, B), L).'],
             ['|: ', 'true.', 'W = tea.', 'likes(bob,A) :-\n    likes(ann,A).', 'L = [ann-tea,bob-tea,eve-milk]']),
    'trace': (['[user].', 'p(1).  p(2).', 'q(X) :- p(X), X > 1.', 'end_of_file.', 'trace.', 'q(X).', 'notrace.', 'q(X).'],
              [' call: q(_', '  call: p(_', '  exit: p(1)', '  redo: p(1)', '  exit: p(2)', ' exit: q(2)', 'X = 2', 'true.', '?- q(X).\nX = 2']),
    # the same with keys waiting, for then a call looks for Ctrl-C first
    'trace and keys': (['[user].', 'p(1).  p(2).', 'q(X) :- p(X), X > 1.', 'end_of_file.', 'trace.', 'q(X).', '% ' + 'x' * 180, '% ' + 'x' * 180, 'notrace.'],
                       [' call: q(_', '  call: p(_', '  exit: p(1)', '  redo: p(1)', '  exit: p(2)', ' exit: q(2)', 'X = 2', 'true.']),
    # more than 256 keys are waiting when it asks whether there should be another answer, and none of them gets lost
    'keys ahead': (['X = 1 ; X = 2.'] + ['Y = %d.' % n for n in range(100, 150)], ['Y = %d.\nY = %d.' % (n, n) for n in range(100, 150)]),
    'files': (['[nothing].', 'see(nothing).', "tell('A.PL'), write('a(1). a(b, . a(2).'), nl, write('a(3).'), nl, told.", '[a].', 'findall(X, a(X), L).'],
              ["there is no file nothing", "there is no file nothing", 'line 1: something is missing', 'L = [1,2,3]']),
    # a file that is read again takes the place of what it said before
    'again': (["tell('A.PL'), write('a(1). a(2).'), nl, told.", '[a].', '[a].', 'findall(X, a(X), L).', '[user].', 'a(7).', 'b(1).', 'end_of_file.', '[user].', 'b(2).', 'end_of_file.',
               'findall(X, b(X), L).', '[a].', 'findall(X, a(X), L).', 'see(a), get_char(C), seen.'], ['L = [1,2].', 'L = [2].', 'L = [1,2].', 'C = a.']),
    # a program may have a predicate of its own with a name from the library, and the dialogue goes on as before
    'own words': (['[user].', 'write(X) :- put_char(x).', 'writeq(_).', 'nl :- fail.', 'append(mine).', 'last(X, [X]).', 'last(X, [_|T]) :- last(X, T).', 'end_of_file.', 'X = f(Y), write(a).', 'last(X, [1, 2]).', '',
                   'max_list([3, 9, 2], M).', 'atom_length(X, N).', 'listing(append).', 'nl.', 'trace.', 'append(mine).', 'atom(X) :- true.', 'assertz(atom(_)).', 'assertz(atom_length(_, 7)), atom_length(abc, N).'],
                  ['x\nX = f(_', 'X = 2.', 'M = 9.', 'a variable has no value in ', 'append(mine).', 'false.', ' call: append(mine)\n exit: append(mine)\ntrue.', 'no procedure (:-)/2', 'atom/1 cannot be changed', 'N = 7.']),
    'memory': (['[user].', 'deep(X) :- deep(f(X)).', 'rec(N) :- M is N + 1, rec(M), true.', 'fill(N) :- assertz(fact(N, some, words, [N])), M is N + 1, fill(M).', 'all(N) :- findall(X, between(1, N, X), L), length(L, M), write(M), nl.',
                'names(N) :- atom_codes(N, L), atom_codes(A, [120|L]), assertz(nm(A)), M is N + 1, names(M).', 'loop(0) :- !.', 'loop(N) :- M is N - 1, loop(M).', 'end_of_file.',
                'deep(a).', 'rec(0).', 'catch(deep(a), _, true).', 'fill(1).', 'retractall(fact(_, _, _, _)).', 'fill(1).', 'fact(300, X, _, _).', 'retractall(fact(_, _, _, _)).', 'all(3000).', 'all(800).', 'loop(30000).', 'names(1).', 'retractall(nm(_)).', 'all(300).'],
               ['deep(a).\n\nmemory is full\n', 'rec(0).\n\nmemory is full\n', 'true).\n\nmemory is full\n', 'fill(1).\n\nmemory is full\n', 'true.', 'fill(1).\n\nmemory is full\n', 'X = some', 'true.', 'all(3000).\n\nmemory is full\n', '800\ntrue.', 'loop(30000).\ntrue.', 'memory is full', 'true.', '300\ntrue.']),
}
# Ctrl-C comes when the question has been typed and there is nothing more to type
STOPS = ['repeat, fail.', 'catch((repeat, fail), _, true).', 'findall(X, (repeat, assertz(q(1)), retract(q(1)), fail), L).', 'repeat, write(x), fail.', 'setof(X, (repeat, fail), L).', 'length(L, N), N < 0.']


def on(screen, wanted):
    """What did not come, or None."""
    at = 0
    for text in wanted:
        there = screen.find(text, at)
        if there < 0:
            return text
        at = there + len(text)


def talk(name):
    lines, wanted = SESSIONS[name]
    with tempfile.TemporaryDirectory() as d:
        os.mkdir(d + '/c')
        if name.isupper():
            lines = [f'[{name.lower()}].'] + lines
            with open(os.path.join(PROGRAMS, name + '.PL')) as f, open(f'{d}/c/{name}.PL', 'w') as g:
                g.write(f.read())
        subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'card.py'), 'make', d + '/card.img', d + '/c'], capture_output=True, check=True)
        keys = ''.join(line if set(line) == {';'} else line + '\r' for line in lines)
        screen = harness_prolog.run(keys.encode('latin-1'), card=d + '/card.img', maxsteps=3_000_000_000).decode('latin-1').replace('\r', '')
    return screen, on(screen, wanted), dict(harness_prolog.last)


def manual(_):
    """What docs/prolog.md shows is typed at the machine in one go, and the screen has to be the same. ; is pressed where the page has one behind an answer. Where Enter was
    pressed instead nothing shows it: so the block says which of its questions that were, as ```text enter=1,3"""
    text = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'docs', 'prolog.md')).read().split('## Every predicate')[0]
    keys, wanted = '', []
    for info, block in re.findall(r'(?m)^```(.*)\n((?:.*\n)*?)```$', text):
        if '?- ' not in block:
            continue
        enter = re.findall(r'\d+', info)
        asked = re.split(r'(?m)^(?=\?- )', block)[1:]
        for number, question in enumerate(asked, 1):
            lines = question.rstrip('\n').split('\n')
            keys += ''.join(line[3:] + '\r' for line in lines if line[:3] in ('?- ', '|: ', '|  ')) + ';' * sum(line.endswith(' ;') for line in lines)
            keys += '\r' * (str(number) in enter)
        wanted.append(block.rstrip('\n'))
    with tempfile.TemporaryDirectory() as d:
        os.mkdir(d + '/c')
        subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'card.py'), 'make', d + '/card.img', d + '/c'], capture_output=True, check=True)
        screen = harness_prolog.run(keys.encode('latin-1'), card=d + '/card.img', maxsteps=3_000_000_000).decode('latin-1').replace('\r', '')
    lines, said = '\n'.join(wanted).split('\n'), [line.rstrip(' ') if line[:3] != '?- ' else line for line in screen[screen.index('?- '):].split('\n')]        # (files. ends its names with spaces)
    wrong = next((w for w, s in zip(lines, said) if w != s), None if len(said) == len(lines) + 1 else f'{len(lines)} lines')      # (the last is the prompt)
    return screen, wrong, dict(harness_prolog.last)


def stop(question):
    before = len(harness_prolog.run(b''))
    screen = harness_prolog.run(question.encode() + b'\r', timed=[(before + len(question) + 2, b'\x03X = 1.\r')], maxsteps=300_000_000).decode('latin-1').replace('\r', '')
    return screen, on(screen, ['stopped\n', '?- X = 1.\nX = 1.\n?- ']), dict(harness_prolog.last)


def main():
    names = [a for a in sys.argv[1:] if not a.startswith('-')] or list(SESSIONS) + ['manual', 'stop']
    jobs = [(n, manual if n == 'manual' else talk, n) for n in names if n != 'stop'] + [(q, stop, q) for q in STOPS if 'stop' in names]
    good = 0
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        for (name, _, _), (screen, missing, last) in zip(jobs, pool.map(lambda job: job[1](job[2]), jobs)):
            good += missing is None
            if missing is not None or '-v' in sys.argv:
                print('=====', name, '' if missing is None else f'<<< this did not come: {missing!r}', last)
                print(screen)
    print(f'{good} of {len(jobs)} sessions went as they should')
    sys.exit(good != len(jobs))


if __name__ == '__main__':
    main()
