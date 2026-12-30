#!/usr/bin/env python3
"""Test the Lisp in ROM bank 4.

    python3 tools/test_lisp.py              # the written tests, the limits, the card, the programs
    python3 tools/test_lisp.py --random 500 # and so many random programs
    python3 tools/test_lisp.py --stress     # all of it again on the build that collects before every cons
    python3 tools/test_lisp.py --long       # and the slow ones: a function that calls itself last, a million times

Most tests type the same keys at the ROM, on the fast model, and at tools/ref_lisp.py, a
second Lisp written from the manual, and compare every byte that comes back. What the
reference does not have (the card, the pretty printer, random, key, and running out of
cells or of stack) is held against answers written here.

tools/build_roms.sh makes both builds: lisp.bin, and lisp-stress.bin, which has
2,048 cells and collects before every single cons.
"""
import argparse
import contextlib
import io
import json
import multiprocessing
import os
import random
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import card as cardfile             # noqa: E402
import harness_lisp                 # noqa: E402
import places                                             # noqa: E402
import ref_lisp                     # noqa: E402

ROOT = harness_lisp.ROOT
STEPS = {'lisp': 600_000_000, 'lisp-stress': 60_000_000_000}        # as long as a session may take
BOOT = {}                                                           # the steps of power-on, for each build
failed = []


def fail(text):
    failed.append(text)
    print('FAIL ' + text)


def keys(text):
    return text.replace('\n', '\r').encode('latin-1')


def show(data):
    return data.decode('latin-1').replace('\r', '')


def both(args):
    """One session at the ROM and at the reference. Returns None if they agree, or what each said."""
    text, rom = args
    typed = keys(text)
    got, want = harness_lisp.run(typed, rom=rom, maxsteps=STEPS[rom]), ref_lisp.run(typed)
    if harness_lisp.last['ended'] != 'needkey':
        return text, f'(the run ended with {harness_lisp.last["ended"]})\n' + show(got)[-300:], show(want)[-300:]
    if got != want:
        g, w = show(got).split('\n'), show(want).split('\n')
        at = next((i for i, (a, b) in enumerate(zip(g, w)) if a != b), min(len(g), len(w)))
        return text, '\n'.join(g[max(0, at - 3):at + 3]), '\n'.join(w[max(0, at - 3):at + 3])
    return None


# ---- the written tests: every name, and every error. Each is a session, typed from power-on.
WRITTEN = [
    # the core
    '''(quote a)\n'a\n''(a)\n(quote (1 2 . 3))\n(quote)\n()\nnil\nt\n(car '(a b))\n(cdr '(a b))\n(car nil)\n(cdr nil)\n(cons 1 2)\n(cons 1 nil)\n(cons '(a) '(b))\n''',
    '''(eq 'a 'a)\n(eq 'a 'b)\n(eq 3 3)\n(eq 3 4)\n(eq '(a) '(a))\n(eq nil nil)\n(eq "a" "a")\n(= 5 5)\n(= 'a 'a)\n(= -1 65535)\n(atom 'a)\n(atom 1)\n(atom nil)\n(atom '(a))\n(atom "s")\n(atom car)\n(atom (lambda (x) x))\n''',
    '''(if t 1 2)\n(if nil 1 2)\n(if nil 1)\n(if 0 'yes 'no)\n(if)\n(if t)\n(if '(a) (car '(x)) (car 5))\n''',
    '''(lambda (x) x)\n((lambda (x) (cons x x)) 'a)\n((lambda (x y) (cons y x)) 1 2)\n((lambda x x) 1 2 3)\n((lambda (a . b) b) 1 2 3)\n((lambda (a b) b) 1)\n((lambda (a) a) 1 2 3)\n((lambda ()) 1)\n((lambda () 7))\n(lambda)\n((lambda))\n((lambda (x) 1 2 x) 9)\n''',
    '''(define x 5)\nx\n(define y)\ny\n(define (sq n) (* n n))\n(sq 12)\nsq\n(define (k) 'done)\n(k)\n(define (v . a) a)\n(v)\n(v 1 2)\n(define z (cons x x))\nz\n(define x 6)\nx\nz\n(define first car)\n(first '(a b))\nfirst\n''',
    # lexical scope: a function remembers the variables around it where it was made
    '''(define (adder n) (lambda (x) (+ x n)))\n(define add3 (adder 3))\n(add3 4)\n(define n 100)\n(add3 4)\n(define (counter) (let ((c 0)) (lambda () (setq c (+ c 1)))))\n(define c1 (counter))\n(define c2 (counter))\n(c1)\n(c1)\n(c2)\n(c1)\nadd3\n''',
    '''(define x 1)\n(define (f) x)\n(define (g x) (f))\n(g 2)\n(define (h x) (setq x (+ x 1)) x)\n(h 5)\nx\n(setq x 9)\n(f)\n(setq new 3)\nnew\n(define (s) (setq deep 4))\n(s)\ndeep\n''',
    # numbers
    '''(+ 1 2)\n(+ 32767 1)\n(- 5 9)\n(- -32768 1)\n(* 6 7)\n(* 300 300)\n(* -3 4)\n(* -3 -4)\n(/ 7 2)\n(/ -7 2)\n(/ 7 -2)\n(/ -7 -2)\n(mod 7 2)\n(mod -7 2)\n(mod 7 -2)\n(mod -7 -2)\n(/ 0 5)\n(/ 32767 1)\n(/ -32768 -1)\n(mod 100 7)\n''',
    '''(< 1 2)\n(< 2 1)\n(< 1 1)\n(< -5 3)\n(< 3 -5)\n(< -32768 32767)\n(> 2 1)\n(> 1 2)\n(> -1 -2)\n(> 32767 -32768)\n(number 5)\n(number 'a)\n(number nil)\n(number '(1))\n0\n-0\n32767\n32768\n65535\n65536\n-32768\n70000\n-5\n- \n-a\n1a\n+5\n''',
    # list and null and not, and the library
    '''(list)\n(list 1)\n(list 1 2 3)\n(list 'a (list 'b) "c")\n(null nil)\n(null 1)\n(null '(a))\n(not nil)\n(not t)\n(not 0)\n(cadr '(1 2 3))\n(cddr '(1 2 3))\n(caddr '(1 2 3))\n(length nil)\n(length '(a b c))\n(append '(1 2) '(3))\n(append nil '(3))\n(append '(1) nil)\n(reverse '(1 2 3))\n(reverse nil)\n''',
    '''(mapcar car '((a 1) (b 2)))\n(mapcar (lambda (x) (* x x)) '(1 2 3))\n(mapcar car nil)\n(equal '(1 (2 3)) '(1 (2 3)))\n(equal '(1 2) '(1 3))\n(equal 'a 'a)\n(equal 5 5)\n(equal '(a) 'a)\n(equal nil nil)\n(member 2 '(1 2 3))\n(member 9 '(1 2 3))\n(member '(a) '((b) (a) c))\n(assoc 'b '((a . 1) (b . 2)))\n(assoc 'z '((a . 1)))\n(assoc 2 '((1 one) (2 two)))\n(apply + '(1 2))\n(apply list '(1 2 3))\n(apply (lambda (x . y) y) '(1 2 3))\n(apply car '((a b)))\n(eval '(+ 1 2))\n(eval ''a)\n(eval 5)\n(define q '(* 2 3))\n(eval q)\n(eval (list 'car ''(x y)))\n''',
    # cond let and or progn setq
    '''(cond)\n(cond (nil 1))\n(cond (nil 1) (t 2))\n(cond (5))\n(cond (nil) (7))\n(cond ((< 1 2) 'a 'b) (t 'c))\n(cond ((car nil) 1) ((cdr '(a)) 2) ('else 3))\n(let ((a 1) (b 2)) (+ a b))\n(let () 5)\n(let ((a 1)) (let ((a 2) (b a)) (list a b)))\n(let ((a)) a)\n(let ((x 1) (y 2)))\n(define a 10)\n(let ((a 1) (b a)) b)\n(and)\n(and 1)\n(and 1 nil 3)\n(and 1 2 3)\n(or)\n(or nil)\n(or nil 2 3)\n(or nil nil)\n(progn)\n(progn 1 2 3)\n(progn (setq w 1) (setq w (+ w 1)) w)\n''',
    # print princ terpri read emit, strings, comments
    '''(print 'a)\n(print "a b")\n(princ "a b")\n(princ 'a)\n(print '(1 "two" three))\n(princ '(1 "two" three))\n(terpri)\n(progn (princ "x") (terpri) (princ "y") 5)\n(emit 65)\n(progn (emit 72) (emit 105) (terpri))\n"a string"\n""\n(princ "")\n(eq "abc" "abc")\n''',
    '''; a comment\n(+ 1 2) ; another\n(list 1 ; in a list\n  2)\n(quote ; here\n  a)\n(read)\n(a b)\n(read) 5\n(cons (read) (read)) x y\n(define (ask) (princ "? ") (read))\n(ask)\n(1 2\n3)\n(list (read)\n (read))\n1 2\n''',
    # brackets over several lines, and several things on a line
    '''(define (f x)\n  (cond ((null x)\n     0)\n    (t (+ 1\n   (f (cdr x))))))\n(f '(a b c))\n1 2 3\n(+ 1 2) (+ 3 4)\n'(a\nb\nc)\n(list "a\nb")\n\n   \n(car\n\n'(z))\n''',
    # dots, quotes, and what is printed
    '''\'(a . b)\n'(a b . c)\n'(a . (b . (c . nil)))\n'((a . b) . (c . d))\n'(quote a)\n'(quote a b)\n'(quote)\n'(quote . a)\n''a\n'(1 'x (quote y))\n(cons 'quote '(a))\n(cons 'quote 'a)\n(list 'quote 'a 'b)\n'(a 'b . c)\n(lambda (x) 'y)\n''',
    # macros
    '''(define when (macro (c . body) (list 'if c (cons 'progn body))))\n(when t 1 2)\n(when nil 1 2)\nwhen\n(define (m x) (when (> x 1) 'big))\n(m 5)\n(m 0)\n(define inc (macro (v) (list 'setq v (list '+ v 1))))\n(define i 5)\n(inc i)\ni\n((macro (x) x) (+ 1 2))\n(macro (a) a)\n''',
    # rplaca and rplacd
    '''(define p (list 1 2 3))\n(rplaca p 9)\np\n(rplacd p '(8))\np\n(progn (rplacd (cdr p) p) 'ring)\n(car (cdr (cdr p)))\n(rplaca 5 1)\n(rplacd nil 1)\n(rplaca 'a 1)\n''',
    # errors: each says what was wrong, and everything defined is still there
    '''(define keep 42)\nfoo\n(foo 1)\n(car 5)\n(cdr 'a)\n(car "s")\n(1 2)\n(nil)\n("s" 1)\n('a 1)\n(keep 1)\n((car '(5)) 1)\n(+ 1 'a)\n(+ 'a 1)\n(+ 'a 'b)\n(- nil 1)\n(* 2 '(1))\n(/ 1 0)\n(mod 1 0)\n(/ 'a 0)\n(< 1 'a)\n(< 'a 1)\n(> 1 'a)\n(> 'a 1)\n(> 'a 'b)\nkeep\n''',
    '''(cons 1)\n(cons)\n(cons 1 2 3)\n(car)\n(car 1 2)\n(eq 1)\n(terpri 1)\n(read 1)\n(apply +)\n(eval)\n(define plus +)\n(plus 1)\n(print)\n(null)\n(atom 1 2)\n(emit 'a)\n(emit)\n''',
    '''(define 5 1)\n(define nil 1)\n(define (5) 1)\n(define)\n(setq 5 1)\n(setq nil 1)\n(setq)\n(lambda (1) 1)\n(lambda (a . 2) 1)\n(lambda (a nil) 1)\n(let ((1 2)) 3)\n(let (a) 3)\n(let ((nil 2)) 3)\n(let 5 3)\n(cond 5)\n(cond (t . 5))\n(if . 5)\n(car . 5)\n(list 1 . 2)\n(progn . 1)\n(and . 1)\n(or . 1)\n(quote . 1)\n(define x . 1)\n''',
    ''')\n(+ 1 2))\n(list 1 2)) (+ 1 1)\n(apply if '(t 1 2))\n(apply quote '(a))\n(apply 5 '(1))\n(apply 'foo '(1))\n(apply car '(1 . 2))\n(apply car 5)\n(apply (macro (x) x) '(1))\n(define iff if)\n(iff nil 1 2)\n(define q quote)\n(q a)\nif\nquote\ncar\n(list car if)\n''',
    '''(define (f a b) (list a b))\n(f)\n(f 1)\n(f 1 2 3)\n(define (g a) (setq a 5) a)\n(g)\n(define (h a . r) (list a r))\n(h)\n(h 1)\n(h 1 2)\n(define (w) nil)\n(w 1 2 3)\n(define t2 t)\n(define (n nilx) nil)\n(n 1 2)\n(define (k a . r) (setq r 5) r)\n(k 1 2)\n(k 1)\n''',
    # a name can be a parameter and a built-in
    '''(define (f list) (car list))\n(f '(1 2))\n(list 1 2)\n(define (g car) (car '(1 2)))\n(g cdr)\n(car '(1 2))\n(let ((cons list)) (cons 1 2))\n(cons 1 2)\n(define (h if) if)\n(h 5)\n(if t 1 2)\n(let ((t nil)) t)\nt\n''',
    # values of every kind as things to print and compare
    '''(list 'a 1 -1 "s" nil t car (lambda (x) x) (macro (y) y) '(a . b))\n(eq car car)\n(eq car cdr)\n(define f (lambda (x) x))\n(eq f f)\n(eq f (lambda (x) x))\n(equal '(1 "a" b) (list 1 "a" 'b))\n(null (lambda () nil))\n(not 'a)\n''',
    # tail calls: the last form of a function, of progn, let, cond, if, and, or
    '''(define (l1 n) (if (= n 0) 'ok (l1 (- n 1))))\n(l1 3000)\n(define (l2 n) (cond ((= n 0) 'ok) (t (l2 (- n 1)))))\n(l2 3000)\n(define (l3 n) (and t (or nil (if (= n 0) 'ok (l3 (- n 1))))))\n(l3 3000)\n(define (l4 n) (let ((m (- n 1))) (progn 1 (if (< m 0) 'ok (l4 m)))))\n(l4 3000)\n(define (ev n) (if (= n 0) t (od (- n 1))))\n(define (od n) (if (= n 0) nil (ev (- n 1))))\n(ev 3001)\n(define (l5 n) (apply (lambda (m) (if (= m 0) 'ok (l5 (- m 1)))) (list n)))\n(l5 3000)\n''',
    # the collector has work: more is made than there are cells
    '''(define (mk n) (if (= n 0) nil (cons n (mk (- n 1)))))\n(define (churn n) (if (= n 0) 'ok (progn (mk 40) (churn (- n 1)))))\n(churn 150)\n(define keep (mk 50))\n(churn 150)\n(length keep)\n(apply + (list (car keep) (cadr keep)))\n(define (deep n) (if (= n 0) 'x (list (deep (- n 1)))))\n(define d (deep 60))\n(churn 100)\nd\n''',
    # a line that is edited as it is typed
    '''(+ 1 3\b2)\n(car '(a b)\b\b\b\bz))\n\b\b(list)\n(princ "a\x7fb")\n''',
]

# ---- random programs. Each is a session of definitions and expressions, some of them wrong on purpose.
ATOMS = ['nil', 't', '0', '1', '2', '3', '-1', '7', '100', '-32768', '32767', "'a", "'b", "'c", '"s"', "'(1 2 3)", "'(a b)", "'((a . 1) (b . 2))",
         "'(1 (2 3) 4)", 'x', 'y', 'z', 'l', 'm']
ONE = ['car', 'cdr', 'cadr', 'cddr', 'atom', 'null', 'not', 'number', 'length', 'reverse', 'list', 'f1', 'f2', 'eval', 'princ', 'print']
TWO = ['cons', 'eq', '=', '+', '-', '*', '/', 'mod', '<', '>', 'append', 'equal', 'member', 'assoc', 'list', 'g1', 'g2', 'mapcar', 'apply']


def expression(rng, depth, names, own=True):
    """own: it may call f1, f2, g1 and g2. Their own bodies may not, or they would call one another for ever."""
    if depth <= 0 or rng.random() < 0.2:
        return rng.choice(ATOMS + names + names)
    kind = rng.random()
    sub = lambda: expression(rng, depth - 1, names, own)        # noqa: E731
    mine = lambda f: own or f not in ('f1', 'f2', 'g1', 'g2', 'eval')        # noqa: E731
    if kind < 0.25:
        return f'({rng.choice([f for f in ONE if mine(f)])} {sub()})'
    if kind < 0.55:
        f = rng.choice([f for f in TWO if mine(f)])
        if f == 'mapcar':
            return f'(mapcar {rng.choice([f for f in ["car", "list", "atom", "f1", "(lambda (v) (cons v v))"] if mine(f)])} {sub()})'
        if f == 'apply':
            return f'(apply {rng.choice([f for f in ["+", "cons", "list", "g1", "f1"] if mine(f)])} (list {sub()} {sub()}))'
        return f'({f} {sub()} {sub()})'
    if kind < 0.62:
        return f'(if {sub()} {sub()} {sub()})'
    if kind < 0.68:
        return f'(cond ({sub()} {sub()}) ({sub()}) (t {sub()}))'
    if kind < 0.74:
        return f'({rng.choice(["and", "or"])} {sub()} {sub()} {sub()})'
    if kind < 0.81:
        v, w = rng.choice('abcd'), rng.choice('efgh')
        return f'(let (({v} {sub()}) ({w} {sub()})) {expression(rng, depth - 1, names + [v, w], own)})'
    if kind < 0.87:
        v = rng.choice('pqr')
        return f'((lambda ({v}) {expression(rng, depth - 1, names + [v], own)}) {sub()})'
    if kind < 0.91:
        return f'(progn {sub()} {sub()})'
    if kind < 0.95:
        return f'(setq {rng.choice(["x", "y", "z"] + names)} {sub()})'
    if kind < 0.97:
        return f'(quote {sub()})'
    return f'(list {sub()} {sub()} {sub()})'


def program(seed):
    rng = random.Random(seed)
    lines = ['(define x 5)', "(define y '(1 2 3))", "(define z 'a)", "(define l '(a b c d))", "(define m '((1 . one) (2 . two)))",
             '(define (f1 a) (if (atom a) (list a) (cdr a)))', '(define (f2 a) (if (number a) (* a 2) a))',
             '(define (g1 a b) (cons b a))', '(define (g2 a b) (if (and (number a) (number b)) (+ a b) (list a b)))']
    for _ in range(rng.randint(4, 10)):
        if rng.random() < 0.2:
            name = rng.choice(['f1', 'f2'])
            lines.append(f'(define ({name} a) {expression(rng, 3, ["a"], False)})')
        elif rng.random() < 0.15:
            name = rng.choice(['g1', 'g2'])
            lines.append(f'(define ({name} a b) {expression(rng, 3, ["a", "b"], False)})')
        else:
            lines.append(expression(rng, rng.randint(2, 5), []))
    return '\n'.join(lines) + '\n'


# ---- what the reference does not have
def expect(text, wanted, rom, what, **more):
    """A session whose answers are written here: wanted is a list of texts that must be in what comes back, in order."""
    got = show(harness_lisp.run(keys(text), rom=rom, **more))
    at = 0
    for piece in wanted:
        found = got.find(piece, at)
        if found < 0:
            fail(f'{what}: no {piece!r} in\n{got[-600:]}')
            return got
        at = found + len(piece)
    return got


def pretty(rom):
    got = expect('''(define (fact n) (if (= n 0) 1 (* n (fact (- n 1)))))
(pp fact)
(define (long-one a b) (cond ((null a) (princ "this is a rather long string of text") (terpri)) ((> a b) (long-one (cdr a) (+ b 1))) (t (let ((x 1) (y 2)) (list x y a b)))))
(pp long-one)
(define m (macro (x) (list 'quote x)))
(pp m)
(define v '(1 "two" (three . 4)))
(pp v)
(pp append)
(pp nothing)
(pp car)
(pp 5)
(pp '(a))
(define (few a . r) (setq r 5))
(few)
(cdr nil)
''', ['(define (fact n) (if (= n 0) 1 (* n (fact (- n 1)))))\nfact\n',
      '(define (long-one a b)\n  (cond ((null a) (princ "this is a rather long string of text") (terpri))\n    ((> a b) (long-one (cdr a) (+ b 1)))\n'
      '    (t (let ((x 1) (y 2)) (list x y a b)))))\nlong-one\n',
      "(define m (macro (x) (list 'quote x)))\nm\n", '(define v \'(1 "two" (three . 4)))\nv\n',
      '(define (append a b) (if (null a) b (cons (car a) (append (cdr a) b))))\nappend\n', '?nothing has no value\n', "(define car 'car)\n",
      '?5 is not a name\n', "?'(a) is not a name\n",             # (the ROM on main never comes back from the first, and prints a define for the second)
      '(few)\n5\n> (cdr nil)\nnil\n'], rom, 'the pretty printer')
    for line in got.split('\n'):
        if len(line) > 79 and not line.startswith('> '):
            fail(f'the pretty printer: a line of {len(line)} characters')


def comforts(rom):
    got = expect('(define (r n) (if (= n 0) nil (cons (random 10) (r (- n 1)))))\n(r 40)\n(random 1)\n(random 0)\n(random \'a)\n(key)\n',
                 ['?division by zero', '?a is not a number', 'nil'], rom, 'random and key')
    numbers = got.split('(r 40)\n')[1].split('\n')[0].strip('()').split()
    if len(numbers) != 40 or not all(0 <= int(n) <= 9 for n in numbers) or len(set(numbers)) < 5:
        fail(f'(random 10), forty times: {numbers}')
    # a key that is pressed while a program runs is kept, and key gives it. With none it gives nil
    session = keys('(define (wait n) (if (= n 0) (key) (wait (- n 1))))\n(wait 300)\n')
    before = len(harness_lisp.run(session, rom=rom)) - len('nil\r\n> ')
    got = show(harness_lisp.run(session, rom=rom, timed=[(before, b'q')]))
    if '(wait 300)\n113\n' not in got:
        fail(f'key: {got[-80:]!r}')
    expect('(cls)\n(at 3 14)\n', ['\x1b[2J\x1b[H', '\x1b[3;14H'], rom, 'cls and at')
    # Ctrl-C stops a program, and what was defined is still there
    session = keys('(define (loop n) (loop (+ n 1)))\n(define kept 7)\n(loop 0)\n')
    before = len(harness_lisp.run(session, rom=rom, maxsteps=BOOT[rom] + 20_000_000))
    got = show(harness_lisp.run(session + keys('kept\n'), rom=rom, timed=[(before, 3)]))
    if not got.endswith('(loop 0)\n?stopped\n> kept\n7\n> '):
        fail(f'Ctrl-C: {got[-120:]!r}')
    session = keys('(define ring (list 1 2 3))\n(rplacd (cddr ring) ring)\n')         # a list in a ring is printed for ever
    before = len(harness_lisp.run(session, rom=rom, maxsteps=BOOT[rom] + 20_000_000))
    got = show(harness_lisp.run(session + keys('(car ring)\n'), rom=rom, timed=[(before, 3)]))
    if not got.endswith('?stopped\n> (car ring)\n1\n> '):
        fail(f'Ctrl-C while printing: {got[-120:]!r}')


LIMITS = ('(len (mk %d))', '(down %d)', '(args %d)', '(car (deep %d))')


def limits(rom, form):
    """Running out is an error, at whatever moment it happens, and what was defined is still there.
    form is one of LIMITS, or None for brackets."""
    setup = '''(define kept '(a b c))
(define (mk n) (if (= n 0) nil (cons n (mk (- n 1)))))
(define (len l) (if (null l) 0 (+ 1 (len (cdr l)))))
(define (deep n) (if (= n 0) 'x (list (deep (- n 1)))))
(define (down n) (cond ((= n 0) 0) (t (let ((m (down (- n 1)))) (+ m 1)))))
(define (args n) (if (= n 0) 0 (car (list (args (- n 1)) n n n))))
'''
    # the stack fills at many different moments: each of these goes one step deeper than the last
    if form:
        low, count = None, 0
        for n in list(range(120, 1400, 97)) + list(range(1400, 4000, 211)):
            got = show(harness_lisp.run(keys(setup + form % n + '\nkept\n(len kept)\n'), rom=rom))
            count += 1
            deep = '?too deep\n' in got
            if deep and low is None:
                low = n
            if not got.endswith('> kept\n(a b c)\n> (len kept)\n3\n> ') or (low is not None and not deep):
                fail(f'{form % n}: {got[-150:]!r}')
                break
        if low is None:
            fail(f'{form}: the stack never filled')
        print(f'{form}: {count} depths. The stack was full from {low} on, or a little before')
        return
    # brackets nested in what is typed, and in what is printed
    got = show(harness_lisp.run(keys(setup + "(define d '" + '(' * 120 + ')' * 120 + ')\n(car (deep 700))\n(deep 5000)\nkept\n'), rom=rom))
    if not got.endswith('?too deep\n> kept\n(a b c)\n> ') or got.count('?too deep') != 1:
        fail(f'deep printing: {got[-200:]!r}')
    symbols = harness_lisp.symbols(rom)
    lines = (symbols['STKEND'] - symbols['STACK']) // 4 // 251 + 1             # each open bracket is 4 bytes of stack: the last of these lines fills it
    got = show(harness_lisp.run(keys(setup + ('(' * 251 + '\n') * lines + 'kept\n'), rom=rom))
    if not got.endswith('?too deep\n> kept\n(a b c)\n> '):
        fail(f'deep reading: {got[-200:]!r}')


FORMS = ['(mk 50)', '(list 1 2 3 4 5 6)', '(+ 1 2)', "'(a b c d e f g h i j)", '(define (new a b) (cons a b))', '(mapcar car (list kept kept kept))',
         '(let ((a 1) (b 2)) (cons a b))', '(append kept kept)', '(read)\n(x y z)', '(print (list "a" 2))', '(pp mk)']


def full(k):
    """The cells run out. Memory is filled to the last cell, k cells are let go, and then each thing in FORMS
    is tried: it has room or it has not. Either way what was defined is still there, and when the cells
    are let go everything works again. (fill has two arguments for what its last call held: that is free
    again after the error, and is what drop starts with.)"""
    text = """(define kept '(a b c))
(define (mk n) (if (= n 0) nil (cons n (mk (- n 1)))))
(define big nil)
(define (fill a b) (setq big (cons nil big)) (fill a b))
(define (drop n) (if (= n 0) 'ok (progn (setq big (cdr big)) (drop (- n 1)))))
"""
    for form in FORMS:
        text += f'(fill 1 2)\n(drop {k})\n{form}\nkept\n'
    text += "(setq big nil)\n(length (mk 50))\nkept\n"
    got = show(harness_lisp.run(keys(text), maxsteps=3_000_000_000))
    wrong = []
    if harness_lisp.last['ended'] != 'needkey':
        wrong.append(f'it ended with {harness_lisp.last["ended"]}')
    if got.count('?out of cells\n') < len(FORMS) or got.count('> kept\n(a b c)\n') != len(FORMS) + 1:
        wrong.append(f'{got.count("?out of cells")} times out of cells, and kept was there {got.count(chr(10) + "(a b c)" + chr(10))} times')
    if not got.endswith('> (setq big nil)\nnil\n> (length (mk 50))\n50\n> kept\n(a b c)\n> '):
        wrong.append(f'at the end: {got[-150:]!r}')
    for line in got.split('\n'):
        if line.startswith('?') and line != '?out of cells' and not (line == '?x has no value' and '> (read)\n?out of cells\n> (x y z)\n' + line in got):
            wrong.append(f'it said {line!r}')
    return k, wrong, got.count('?out of cells')


def cells(k):
    k, wrong, times = full(k)
    for text in wrong:
        fail(f'out of cells, with {k} free: {text}')
    print(f'out of cells: with {k} free, {len(FORMS)} things tried on the last few cells: {times} times')


# ---- the card
CARD_DEFS = """(define (fact n) (if (= n 0) 1 (* n (fact (- n 1)))))
(define data '(1 "two" (three . 4) -5))
(define (long-one a b) (cond ((null a) (princ "this is a rather long string of text") (terpri)) ((> a b) (long-one (cdr a) (+ b 1))) (t (let ((x 1) (y 2)) (list x y a b)))))
(define twice (macro (x) (list 'progn x x)))
(define n 42)
(define s "a string")
(define unused-name)
"""


def card_tests(rom, tmp):
    path = lambda name: os.path.join(tmp, name)         # noqa: E731
    blank = cardfile.Card()
    blank.format()
    open(path('blank.img'), 'wb').write(blank.image())
    use = "(fact 6)\ndata\n(long-one nil 0)\n(long-one '(9) 3)\n(define c 0)\n(twice (setq c (+ c 1)))\nn\ns\n(pp long-one)\n"
    # save, list, load in a machine that knows nothing, delete
    got = show(harness_lisp.run(keys(CARD_DEFS + '(files)\n(save "work")\n(save \'other)\n(save "a.b")\n(files)\n(delete "other")\n(files)\n(delete "other")\n(load "nosuch")\n' + use),
                                rom=rom, card=path('blank.img'), card_out=path('saved.img')))
    for piece in ('> (files)\nnil\n> (save "work")\nt\n', '> (files)\nWORK.LSP        OTHER.LSP       \nnil\n', '> (delete "other")\nt\n> (files)\nWORK.LSP        \nnil\n',
                  '?"other" not found\n', '?"nosuch" not found\n'):
        if piece not in got:
            fail(f'the card: no {piece!r} in {got[-900:]!r}')
    if harness_lisp.last['card']:
        fail(f'the card found fault with how it was driven: {harness_lisp.last["card"][:3]}')
    answers = got.split('(load "nosuch")')[1].split('\n', 2)[2]
    saved = cardfile.Card(open(path('saved.img'), 'rb').read())
    text = saved.read(b'WORK.LSP')
    if [name for _, name, _ in saved.files()] != [b'WORK.LSP', b'A.B'] or b'\x00' in text or not text.endswith(b'\r\n') or saved.read(b'A.B') != text:
        fail(f'the card: the files are {saved.files()}')
    if any(len(line) > 78 for line in text.split(b'\r\n')):
        fail('the card: a saved line is longer than 78 characters')
    again = show(harness_lisp.run(keys('(load "work")\n' + use), rom=rom, card=path('saved.img')))
    if again.split('(load "work")\n', 1)[1] != '> ' + answers.split('> ', 1)[1] and again.split('(load "work")\n', 1)[1] != answers:
        fail(f'the card: what was loaded does not do what was saved\n{again[-700:]}\n---\n{answers[-700:]}')
    # what is saved is what the reference prints for the same definitions, loaded there as text
    back = show(ref_lisp.run(keys(text.decode().replace('\r\n', '\n') + "(fact 6)\ndata\nn\ns\n")))
    if not back.endswith('> (fact 6)\n720\n> data\n(1 "two" (three . 4) -5)\n> n\n42\n> s\n"a string"\n> '):
        fail(f'the card: the saved text does not read back: {back[-300:]!r}')
    # a file typed on a PC: comments, line ends of every kind, several things on a line, and more than one sector
    pc = cardfile.Card()
    pc.format()
    typed = b'; made on a PC\n(define (sq x)\n  (* x x))   ; the square\r\n\r\n(define a 1) (define b 2)\r(define (tri n) (if (= n 0) 0 (+ n (tri (- n 1)))))\n'
    typed += b''.join(b'(define v%d (quote (%s)))\n' % (i, b' '.join(b'%d' % (i * j) for j in range(12))) for i in range(40))
    typed += b'(princ "loaded")(terpri)\n(define last-one (sq 12))'
    pc.write(b'PC.LSP', typed)
    for name in sorted(os.listdir(places.programs('lisp'))):
        pc.write(name.encode(), open(os.path.join(places.programs('lisp'), name), 'rb').read().replace(b'\n', b'\r\n'))
    open(path('pc.img'), 'wb').write(pc.image())
    got = show(harness_lisp.run(keys('(load "pc")\n(sq 9)\n(+ a b)\n(tri 10)\nv39\nlast-one\n(load "hanoi")\n(hanoi 2)\n(load \'deriv)\n(deriv \'(* x x) \'x)\n'),
                                rom=rom, card=path('pc.img')))
    want = ('> (load "pc")\nloaded\n> (sq 9)\n81\n> (+ a b)\n3\n> (tri 10)\n55\n> v39\n(0 39 78 117 156 195 234 273 312 351 390 429)\n> last-one\n144\n> (load "hanoi")\n'
            '> (hanoi 2)\nMove disc 1 from a to b\nMove disc 2 from a to c\nMove disc 1 from b to c\ndone\n> (load \'deriv)\n> (deriv \'(* x x) \'x)\n(* 2 x)\n> ')
    if not got.endswith(want) or harness_lisp.last['card']:
        fail(f'a file made on a PC: {got[-500:]!r} {harness_lisp.last["card"][:2]}')
    # cards that cannot be used: none, one that is not ours (which is not written to), an old one
    odd = cardfile.Card()
    odd.sectors[0] = bytearray(b'XX' + bytes(510))
    open(path('odd.img'), 'wb').write(odd.image() or bytes(512))
    for what, more, said in (('no card', dict(card='', opts='out=1'), '?no card\n'), ('a card that is not ours', dict(card=path('odd.img'), card_out=path('odd2.img')), '?card not formatted\n'),
                             ('an old card', dict(card=path('blank.img'), opts='kind=1'), '?card error\n')):
        got = show(harness_lisp.run(keys('(define kept 7)\n(save "x")\n(load "x")\n(files)\n(delete "x")\nkept\n'), rom=rom, **more))
        if got.count(said) != 4 or not got.endswith('> kept\n7\n> '):
            fail(f'{what}: {got[-300:]!r}')
    if open(path('odd2.img'), 'rb').read()[:512] != bytes(odd.sectors[0]) or len(open(path('odd2.img'), 'rb').read()) > 512:
        fail('a card that is not ours was written to')
    print('the card: save, load, files and delete; a file from a PC; cards that cannot be used')


PULLS = 4                           # so many parts, that run side by side


def pulled(rom, part):
    """The card is pulled out, at every kind of moment of a save and of a load. Lisp says so, and what was typed is still there."""
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, 'blank.img')
        blank = cardfile.Card()
        blank.format()
        open(path, 'wb').write(blank.image())
        session = keys(CARD_DEFS + '(save "work")\n(load "work")\n')
        harness_lisp.run(session, rom=rom, card=path)
        whole = harness_lisp.last['clocks']
        moments = sorted(set(range(1, whole, max(1, whole // 60))) | {whole - 5, whole - 500})[part::PULLS]
        for at in moments:
            got = show(harness_lisp.run(session + keys('(fact 5)\n'), rom=rom, card=path, opts=f'pull={at}'))
            if not got.endswith('> (fact 5)\n120\n> ') or harness_lisp.last['ended'] != 'needkey':
                fail(f'the card pulled out after {at} of {whole} clocks: {got[-200:]!r}')
                break
        print(f'the card pulled out at {len(moments)} moments of a save and a load')


# ---- the programs in banks/languages/lisp/programs
PROGRAMS = {
    'EVAL': "(lisp)\n(define fact (lambda (n) (if (= n 0) 1 (* n (fact (- n 1))))))\n(fact 5)\n((lambda (x y) (cons y x)) 'a 'b)\n"
            "(define map (lambda (f l) (if (null l) nil (cons (f (car l)) (map f (cdr l))))))\n(map (lambda (n) (* n n)) '(1 2 3))\n(if (eq 'a 'b) 'same 'other)\n",
    'HANOI': '(hanoi 3)\n(moves 5)\n',
    'QUEENS': '(queens 4)\n(queens 5)\n',
    'DERIV': "(deriv '(* x x) 'x)\n(deriv '(+ (* 3 (* x x)) (* 5 x)) 'x)\n(deriv 7 'x)\n(deriv '(+ x y) 'y)\n(deriv '(* (+ x 1) (+ x 2)) 'x)\n(deriv '(- x 1) 'x)\n",
    'ELIZA': '(eliza)\n(hello)\n(i am tired of my job)\n(my mother made me come here)\n(you are a machine)\nhello\n(i feel that you are not listening to me)\n(bye)\n',
}


def programs(rom):
    for name, typed in PROGRAMS.items():
        source = open(os.path.join(places.programs('lisp'), name + '.LSP')).read()
        result = both((source + typed + '(+ 1 1)\n', rom))
        if result:
            fail(f'{name}.LSP:\n--- the ROM\n{result[1]}\n--- the reference\n{result[2]}')
    source = open(os.path.join(places.programs('lisp'), 'CHASE.LSP')).read()
    before = len(harness_lisp.run(keys(source), rom=rom)) + len('(chase)\r\n')      # the game's keys are pressed as it starts: they are kept
    got = show(harness_lisp.run(keys(source + '(chase)\n'), rom=rom, timed=[(before, b'ddsswwaaddq' + keys('(+ 1 1)\n'))]))
    if not got.endswith('bye\n> (+ 1 1)\n2\n> ') or got.count('@') < 9 or '\x1b[2J' not in got:
        fail(f'CHASE.LSP: {got[-200:]!r}')
    print(f'the programs: {", ".join(PROGRAMS)} do what the reference says, and CHASE plays')


def card(rom):
    with tempfile.TemporaryDirectory() as tmp:
        card_tests(rom, tmp)


def session(rom, what, text):
    result = both((text, rom))
    if result:
        text, got, want = result
        fail(f'{what}:\n--- the ROM\n{got}\n--- the reference\n{want}\n')


def long(rom):
    """A function that calls itself last, a million times: the stack and the cells stay as they are."""
    text = '(define (count a b) (cond ((= a 0) (quote done)) ((= b 0) (count (- a 1) 1000)) (t (count a (- b 1)))))\n(count 1000 1000)\n'
    got = show(harness_lisp.run(keys(text), rom=rom, maxsteps=40_000_000_000))
    if not got.endswith('> (count 1000 1000)\ndone\n> '):
        fail(f'a million calls: {got[-100:]!r}')
    print(f'a function that calls itself last, 1,001,000 times: {harness_lisp.last["steps"] / 7372800:,.0f} seconds of the machine\'s time')


def boot(steps):
    BOOT.update(steps)


def work(job):
    """One of main's jobs, in a process of its own: what it printed, and what failed."""
    failed.clear()
    with contextlib.redirect_stdout(io.StringIO()) as said:
        job[0](*job[1:])
    return said.getvalue(), list(failed)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--random', type=int, default=60)
    ap.add_argument('--seed', type=int, default=1)
    ap.add_argument('--stress', action='store_true')
    ap.add_argument('--long', action='store_true')
    ap.add_argument('--only', default='')
    args = ap.parse_args()
    rom = 'lisp-stress' if args.stress else 'lisp'
    harness_lisp.run(b'', rom=rom)                              # (builds the model)
    BOOT[rom] = harness_lisp.last['steps']
    symbols = harness_lisp.symbols(rom)

    # the rule of the pages: no page of the core is longer than 256 bytes
    for n in range(1, 9):
        if f'PGEND{n}' in symbols:
            start, end = symbols['CORE'] + 256 * (n - 1), symbols[f'PGEND{n}']
            if not start < end <= start + 256:
                fail(f'page {n} of the core ends at ${end:04X}: it is {end - start} bytes')
            else:
                print(f'page {n} of the core: {end - start} bytes of 256')
    if not 0x2800 <= symbols['CORE'] < max(symbols[n] for n in symbols if n.startswith('PGEND')) <= symbols['BACKS']:
        fail('the core is not in pages $28 to $2D')

    written = WRITTEN
    if args.stress:                                             # (a collection for every cons: the long loops are shorter)
        written = [text.replace('3000', '150').replace('3001', '151').replace('(churn 150)', '(churn 12)').replace('(churn 100)', '(churn 8)') for text in WRITTEN]
    jobs = [(long, rom)] if args.long and not args.stress else []       # everything runs side by side, the longest first. (A collection
                                                                #   for each cell of a million calls would take days)
    if not args.stress:
        jobs += [(cells, k) for k in (0, 1, 2, 3, 4, 5, 6, 8, 11, 15, 20, 30, 45, 70, 110, 200)]
        jobs += [(limits, rom, form) for form in LIMITS + (None,)]
    jobs += [(pulled, rom, part) for part in range(PULLS)] + [(card, rom), (programs, rom), (comforts, rom), (pretty, rom)]
    jobs += [(session, rom, f'written test {i}', text) for i, text in enumerate(written)]
    jobs += [(session, rom, f'random program {i}', program(args.seed * 100000 + i)) for i in range(args.random)]
    if args.only:
        jobs = [job for job in jobs if args.only in ' '.join([job[0].__name__] + [str(x) for x in job[1:3]])]
    with multiprocessing.Pool(initializer=boot, initargs=(BOOT,)) as pool:
        for said, wrong in pool.imap(work, jobs, chunksize=1):
            print(said, end="", flush=True)
            failed.extend(wrong)
    print(f'{len(WRITTEN)} written sessions and {args.random} random programs, against the reference: {sum("--- the reference" in text for text in failed)} differ')
    print('FAILED: %d' % len(failed) if failed else 'all passed')
    sys.exit(1 if failed else 0)


if __name__ == '__main__':
    main()
