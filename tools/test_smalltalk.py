#!/usr/bin/env python3
"""The Smalltalk ROM against a second opinion, tools/ref_smalltalk.py: what they print, and what is in memory afterwards.

    python3 tools/test_smalltalk.py             everything: some 30 seconds
    python3 tools/test_smalltalk.py lines       typed lines only
    python3 tools/test_smalltalk.py methods     all methods of the library, and of the study's kernel.st and programs.st, compiled in the ROM:
                                                every one has to come out as the second opinion has it, to the byte
    python3 tools/test_smalltalk.py little      the typed lines again, and programs that make a lot, with very little memory: so the collector comes all the time,
                                                and what is in memory is still the same to the byte. And that nothing is taken back that is still in use
    python3 tools/test_smalltalk.py card        no card, a card without the library, and so on

Everything runs on the fast model, from power-on, with the library read from a card, and every line is typed.
"""
import concurrent.futures
import contextlib
import functools
import io
import os
import random
import re
import sys
import tempfile

import card as cardfile
import harness_smalltalk as st
import harness_vmh11
import ref_smalltalk as ref

STUDY = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'experiments', 'smalltalk')

OWN = {0x10, 0x11} | set(range((ref.VARS << 8) + ref.V['END'] if hasattr(ref, 'V') else 0x162E, (ref.VARS << 8) + 256))     # FREE, which only the image has, and the compiler's table

SESSIONS = {
    'numbers': ['3 + 4', '3 + 4 * 2', '10 - 20', '-5', '- 5', '0', '1', '2', '3', '127', '128', '255', '256', '16383', '-16384', '16384', '16383 + 1', '-16384 - 1', '100 * 163',
                '100 * 164', '-128 * 128', '128 * -128', '-128 * 129', '7 // 2', '-7 // 2', '7 // -2', '-7 // -2', '7 \\\\ 2', '-7 \\\\ 2', '7 \\\\ -2', '-7 \\\\ -2', '1 // 0', '1 \\\\ 0',
                '-16384 // -1', '16383 // 255', '3 < 4', '4 < 3', '-3 < 2', '3 <= 3', '3 >= 4', '3 > 2', '3 = 3', '3 ~= 3', '3 == 3', '3 + 127', '3 + 128', '3 - 127', '3 - 128', '1.5', '99999',
                '3 factorial', '7 factorial', '8 factorial', '3 max: 4', '5 negated', '6 + -4', '5 even', '5 printString', '-120 printString', '255 printString: 16'],
    'things': ["'abc'", "'it''s'", "''", "'abc' , 'def'", "'abc' size", "'abc' at: 2", '$a', '$ ', '#foo', '#foo:bar:', '#+', '#(1 2 3)', '#()', "#(1 $a abc 'text' (2 3) nil true #x foo:bar: + -4)", '#(3 1 2) sort',
               "#(1 2) at: 3", '#(1 2) at: 0', '#(5 6 7) at: 2', 'nil', 'true', 'false', 'nil isNil', '3 isNil', 'false = 4', '0 = nil', 'nil == 0', 'true ~= 2', 'Object', 'Array', 'Array new: 3', "'abc' = 'abc'", "'abc' < 'abd'", "'abc' reversed", 'x', 'Zebra',
               'Zebra <- 5', 'Zebra + 1', 'Zebra := Zebra * 2. Zebra', '(1 to: 5) collect: [:x | x * x]', '#(1 2 3) do: [:x | x print]', "'hello' asSymbol", '3 at: 1', "3 + 'a'", '#foo == #foo'],
    'messages': ['nil foo', '3 foo', "'abc' foo: 1 bar: 2", '3 + 4; * 10', '3 + 4; + 5; + 6', "Object subclass: #Account with: 'balance'", "Account compile: 'balance ^balance'",
                 "Account compile: 'deposit: n balance isNil ifTrue: [balance <- 0]. balance <- balance + n'", 'A <- Account new. A deposit: 100. A deposit: 30. A balance', 'A withdraw: 3', 'A', 'A deposit: 5; deposit: 6; balance',
                 "Account compile: 'balance ^balance + 1000'", 'A balance', "Account subclass: #Saver with: 'rate'", "Saver compile: 'rate: r rate <- r'", "Saver compile: 'balance ^super balance * rate // 100'",
                 "Saver compile: 'doesNotUnderstand: s ^s'", 'S <- Saver new. S rate: 110. S deposit: 200. S balance', 'S zork', 'S zork: 1 zork: 2', 'Account compile: 5', "Account compile: 'foo: ^1'", "Account compile: 'foo ^zz'",
                 "Account compile: '+ x ^balance + x'", 'A + 1', 'Account name', 'Account superclass', 'A class', '3 class', 'nil class', "Object subclass: 'Box' with: 'in'", 'Box new', 'Object subclass: 5', "3 perform: 'factorial'", '3 perform: #+ with: 4', '3 perform: 7', '3 respondsTo: #foo', "3 respondsTo: 'factorial'", 'Object subclass: #account', 'Object subclass: #Object', 'Account subclass: #Account', 'Saver subclass: #Account', 'Object subclass: #+'],
    'blocks': ['[3] value', '[:x | x * x] value: 9', '[:x :y | x + y] value: 3 value: 4', '[] value', '[:x | ] value: 3', '[:x | x] value', '[3] value: 4', '| a | a', '| a b | a <- 3. b <- a + 1. a * b',
               '| a | a <- 3. [a <- a + 1] value. a', '| a | a <- [:x | [:y | x + y]]. (a value: 3) value: 4', 'B <- [:x | | n | n <- x. [n <- n + 1]] value: 5. B value. B value', '3 < 4 ifTrue: [1]', '4 < 3 ifTrue: [1]',
               '4 < 3 ifTrue: [1] ifFalse: [2]', '3 < 4 ifFalse: [1] ifTrue: [2]', '(3 < 4 and: [4 < 5]) ifTrue: [7]', '(3 < 4 and: [5 < 4]) ifTrue: [7]', '(3 < 4 and: [5 < 4]) ifTrue: [7] ifFalse: [8]',
               '(4 < 3 or: [5 < 4]) ifFalse: [7]', '3 < 4 and: [5]', '4 < 3 and: [5]', '4 < 3 or: [5]', '3 < 4 or: [5]', 'nil isNil ifTrue: [5]', '3 isNil ifFalse: [5]', '3 notNil ifTrue: [5]', '3 ifTrue: [5]', 'nil ifTrue: [5]',
               '| i | i <- 0. [i < 10] whileTrue: [i <- i + 3]. i', '| i | i <- 0. [i >= 10] whileFalse: [i <- i + 3]. i', '| s | s <- 0. 1 to: 10 do: [:i | s <- s + i]. s', '| s | s <- 0. 5 timesRepeat: [s <- s + 2]. s',
               '| b | b <- (1 to: 3) collect: [:i | [i * 10]]. (b at: 2) value', '#(1 2 3) inject: 0 into: [:a :b | a + b]', '((1 to: 20) detect: [:x | x * x > 50])', '(1 to: 10) select: [:x | x even]',
               '3 + (1 < 2 ifTrue: [4] ifFalse: [5])', '3 + ([:x | x ifTrue: [4] ifFalse: [5]] value: true)', "Object subclass: #T with: 'a b'", "T compile: 'up: n #(1 2 3 4) do: [:x | x = n ifTrue: [^x * 10]]. ^0'", 'T new up: 3', 'T new up: 9',
               "T compile: 'set a <- 1. #(1 2 3) do: [:x | a <- a * 2 + x]. ^a'", 'T new set', "T compile: 'later ^[:x | ^x]'", 'T new later value: 3', "T compile: 'keep ^[a isNil ifTrue: [a <- 0]. a <- a + 1]'", 'K <- T new keep. K value. K value. K value',
               "T compile: 'fib: n n < 2 ifTrue: [^n]. ^(self fib: n - 1) + (self fib: n - 2)'", 'T new fib: 10', "T compile: 'deep: n n = 0 ifTrue: [^0]. ^(self deep: n - 1) + 1'", 'T new deep: 20', 'T new deep: 500', '3 + 4'],
    'mistakes': ['3 +', ')', '(3', '[3', '3 4', "'abc", '"abc', '"abc" 3', '3 "x" + 4', '$', '#', 'foo', 'foo <- 3', 'nil <- 3', 'super', 'super foo', 'x: 3', '^3', '^', '| a', '|', '3 foo:', '3 Foo', '3; + 4', '| a a | a <- 3. a', '[:x | x <- 3] value: 4',
                 '{3}', '.', '3.', '3. 4', '3.. 4', '', '   ', '#(1 2', '#(1 ] 2)', '3 between: 1 and: 5', '1 to: 3 do: [5]', '3 timesRepeat: [:x | x]', '3 < 4 ifTrue: 5', '3 < 4 ifTrue: [5] ifFalse: 6', '((((((3))))))',
                 '((((((((((((((((((((3))))))))))))))))))))', "'" + 'x' * 200 + "' size", '3 + ' * 60 + '4', 'thisIsNotAName: 3', '3 = 3 = true', 'Object foo; bar', '3 + 4 * 10;', '3; ', '3 + 4;; + 5', '||', '3 negated;. 4', '3 + x <- 4', '| a | 3 + a <- 4', '| a b | a <- b <- 4. a + b'],
}


# What the collector and the stack that goes to memory have to stand. With how much memory (0: all of it)
TREE = ["Object subclass: #Tree with: 'left right key'", "Tree compile: 'key: k key <- k'", "Tree compile: 'left ^left'", "Tree compile: 'right ^right'", "Tree compile: 'key ^key'",
        "Tree compile: 'add: k k < key ifTrue: [left isNil ifTrue: [left <- Tree new key: k] ifFalse: [left add: k]] ifFalse: [right isNil ifTrue: [right <- Tree new key: k] ifFalse: [right add: k]]'",
        "Tree compile: 'do: b left notNil ifTrue: [left do: b]. b value: key. right notNil ifTrue: [right do: b]'",
        "Tree compile: 'find: n self do: [:x | x > n ifTrue: [^x]]. ^nil'"]
CHAIN = ["Object subclass: #Front with: 'next value'", "Front compile: 'next: n value: v next <- n. value <- v'", "Front compile: 'next ^next'", "Front compile: 'value ^value'",
         "Front compile: 'sum | s l | s <- 0. l <- self. [l isNil] whileFalse: [s <- s + (l value at: 1). l <- l next]. ^s'",
         "Object subclass: #Maker", "Maker compile: 'make: n | l | 1 to: n do: [:i | l <- Front new next: l value: (Array new: 1). l value at: 1 put: i \\\\ 7]. ^l'",
         "Maker compile: 'waste: n 1 to: n do: [:i | Array new: i \\\\ 60]'"]
DEEP = ["Object subclass: #D with: 'n'", "D compile: 'down: n n = 0 ifTrue: [^0]. ^(self down: n - 1) + 1'", "D compile: 'down: n do: b n = 0 ifTrue: [^b value: 7]. ^(self down: n - 1 do: b) + 1'",
        "D compile: 'out: n self down: n do: [:x | ^x]. ^0'", "D compile: 'text: n n = 0 ifTrue: [^'''']. ^(self text: n - 1) , ''a'''", "D compile: 'fib: n n < 2 ifTrue: [^n]. ^(self fib: n - 1) + (self fib: n - 2)'",
        "D compile: 'at: n fib: m n = 0 ifTrue: [^self fib: m]. ^(self at: n - 1 fib: m) + 0'", "D compile: 'ever ^self ever'", "D compile: 'ever: x ^self ever: (Array new: 9)'",
        "D compile: 'nest: n by: b ^n = 0 ifTrue: [b value] ifFalse: [self nest: n - 1 by: [n + b value]]'", "D compile: 'row: n | a b c d e f g h | a <- n. h <- n. n = 0 ifTrue: [^0]. ^(self row: n - 1) + h - a + 1'",
        "D compile: 'both: n n = 0 ifTrue: [^0]. self out: 40. ^(self both: n - 1) + (self out: 60)'"]
HARD = [
    ('tree', 3000, TREE + ['T <- Tree new key: 50', '1 to: 60 do: [:i | T add: i * 37 \\\\ 101]', 'T do: [:x | x printString show]. nil', 'T find: 70', 'T find: 1000', 'T <- nil', '3 + 4']),
    ('chain', 0, CHAIN + ['L <- Maker new make: 1500', 'L sum', 'Maker new waste: 1500', 'L sum', 'L <- L next. L sum', 'M <- (1 to: 300) collect: [:i | (1 to: 2) collect: [:j | Array new: j]]', 'Maker new waste: 1000', 'L sum', '((M at: 300) at: 2) size', 'L <- nil. M <- nil', 'Maker new waste: 1000', '3 + 4']),
    ('chain', 7000, CHAIN + ['L <- Maker new make: 400', 'L sum', 'Maker new waste: 500', 'L sum', 'L <- Maker new make: 5000', 'L sum', 'L <- nil', 'L <- Maker new make: 300. L sum']),
    ('deep', 0, DEEP + ['D new down: %d' % n for n in (5, 14, 15, 16, 17, 18, 19, 20, 30, 50, 100, 1000, 2000)] + ['D new out: %d' % n for n in (3, 10, 14, 15, 16, *range(20, 90), 200, 1000)]
     + ['(D new text: 100) size', 'D new at: %d fib: 9' % 14, 'D new ever', '3 + 4', 'D new ever: 3', 'D new nest: 40 by: [1]', 'D new row: 50', 'D new both: 60', "D compile: 'later ^[:x | ^x]'", 'D new later value: 3', '3 + 4']),
    ('deep', 5000, DEEP + ['D new down: 100', 'D new out: 30', 'D new out: 100', '(D new text: 60) size', 'D new at: 12 fib: 9', 'D new down: 3000', 'D new nest: 25 by: [1]', 'D new nest: 200 by: [1]', 'D new row: 30', 'D new both: 20', 'D new ever', '3 + 4']),
    ('pieces', 4000, ['A <- Array new: 60', '1 to: 60 do: [:i | A at: i put: (Array new: 20)]', '1 to: 30 do: [:i | A at: i * 2 put: nil]', '(Array new: 40) size', '(Array new: 500) size', '(Array new: 18) size', 'A <- nil', '(Array new: 1200) size', '(Array new: 16383) size', '(Array new: 5000) size',
                      '(String new: 300) size', '(String new: 126) size', '(String new: 127) size', '3 + 4']),
    ('blocks', 2500, ['B <- [:x | | n | n <- x. [n <- n + 1]] value: 5', 'B value', "C <- [:x | x printString , '!']", "S <- 0. 1 to: 200 do: [:i | S <- (C value: i) size + S]. S", 'B value', '#(1 2 3) collect: [:x | [x] value + ([:y | y] value: x)]', 'B value',
                      "(1 to: 40) inject: 0 into: [:a :b | (Array new: 30). a + b]", 'B value', '[:a | [:b | [:c | a + b + c]]] value: 1', '(([:a | [:b | [:c | a + b + c]]] value: 1) value: 2) value: 3', 'B copy value', 'B inspect'] + ['[:x | x + %d] value: 1' % i for i in range(60)] + ['B value', 'C value: 5']),
    # (an Array in an Array: the inner one is only in V when the outer one asks for memory)
    ('arrays', 1500, ['S <- 0. 1 to: 400 do: [:i | S <- ((#(1 2 (3 4)) at: 3) at: 2) + S \\\\ 1000. Array new: i \\\\ 7]. S', "1 to: 200 do: [:i | S <- #('ab' (#c 'defg' ('hi' $j)))]. S", '3 + 4']),
    ('names', 3000, ["#n%d" % i for i in range(40)] + ["Object compile: 'm%d: x ^x + %d'" % (i % 5, i) for i in range(30)] + ['3 m2: 4', '#n7', '1 to: 100 do: [:i | Array new: 50]. #n7', '3 m4: 1'] + ['#other%d' % i for i in range(200)] + ['3 + 4', '3 m4: 1', '#n8']),
]


def reference(im, lines):
    """The screen, as the second opinion has it"""
    s, out = ref.Session(im), [ref_hello()]
    for line in lines:
        out.append('> ' + line + '\r\n' + s.line(line))
    return ''.join(out) + '> '


def ref_hello():
    return 'VMH11 Smalltalk\r\n'


def differences(ram, im):
    """Where the ROM's memory is not as the second opinion's, but for the pages it works in"""
    skip = {ref.STKL, ref.STKH, ref.CSEL, ref.CPAG, ref.CMETL, ref.CMETP, ref.SCR}
    # (the compiler in the ROM may have had a character in V when the collector came: that has its mark then)
    marks = lambda a: a & 1 if a < 0x10 or a >> 8 == ref.CHARS else 0
    return [a for a in range(im.top) if a >> 8 not in skip and ram[a] != im.mem[a] and not im.unknown[a] and a not in OWN and ram[a] | marks(a) != im.mem[a] | marks(a)]


def session(name, lines, make=ref.library, want_methods=None, little=0):
    """little: only so many bytes of memory"""
    if little:
        make = functools.partial(ref.library, base=ref.END - little)
    im = make()
    before = im.count['methods']
    want = reference(im, lines)
    got = st.run(lines, memory=True, image=make().file(), maxsteps=3_000_000_000)
    bad = []
    if got != want:
        w, g = want.split('\r\n'), got.split('\r\n')
        for i, line in enumerate(w):
            if i >= len(g) or g[i] != line:
                bad.append(f'after {w[i - 1]!r}: it says {g[i] if i < len(g) else None!r}, and not {line!r}')
                if len(bad) > 5: break
    else:
        d = differences(st.ram, im)
        if d:
            bad.append(f'memory is not the same at {len(d)} places, from ${d[0]:04X} on')
    if want_methods is not None and im.count['methods'] - before != want_methods:
        bad.append(f'only {im.count["methods"] - before} of {want_methods} methods were compiled: this test is no good')
    print(f'{name:12}{len(lines):4} lines, {st.last["steps"]:13,} steps, {im.collections:5} collections: ' + ('good' if not bad else 'WRONG'))
    for b in bad:
        print('    ' + b)
    return len(bad)


class Spoiled(ref.Image):
    """A memory where the collector comes whenever something is asked for, or every so many times, and where everything that it calls free is spoiled at once"""
    every, asked, looked = 1, 0, 0

    def room(self, n):
        self.asked += 1
        if self.machine and self.asked % self.every == 0 and not self.collections:      # (after a real collection there are marks, which must stay)
            self.collect(); self.collections = 0; self.looked += 1
            at = self.r(ref.BASE)
            while at < self.free:
                size = self.piece(at)
                if not self.mem[at + 1] & 1:
                    head = 4 if self.mem[at + 1] == 0xFE else 2
                    self.mem[at + head:at + size] = b'\x55' * (size - head)
                elif self.mem[at]:
                    self.mem[at + 1] &= 0xFE
                at += size
        return super().room(n)


def spoiled(name, lines, every):
    """The ROM and the second opinion collect in the same way: so a thing that both forget would show nowhere else. Here the answers have to be those of a memory
    in which nothing is ever taken back"""
    want = reference(ref.library(), lines)
    whole, ref.Image = ref.Image, Spoiled
    try:
        im = ref.library(); im.every = every
        got = reference(im, lines)
    finally:
        ref.Image = whole
    good = got == want
    print(f'{name:12}{len(lines):4} lines, what is free is spoiled {im.looked:6} times: ' + ('good' if good else 'WRONG'))
    if not good:
        w, g = want.split('\r\n'), got.split('\r\n')
        i = next((i for i, (a, b) in enumerate(zip(w, g)) if a != b), min(len(w), len(g)) - 1)
        print(f'    after {w[i - 1]!r}: it says {g[i]!r}, and not {w[i]!r}')
    return not good


def methods(name, path):
    """Every method of a file, compiled in the ROM. Their texts are in memory from the start, in an Array named Texts, and their classes in Places"""
    items = ref.filein(open(path, encoding='latin1').read())
    # (>> is one operator here. The study's compiler took it for two > behind a primitive in a primitive, which kernel.st has once)
    todo = [(*x[:2], x[2].replace('<59>>]', '<59> >]')) for x in items if x[0] == 'method']
    wrong = 0
    for first in range(0, len(todo), 60):
        part = todo[first:first + 60]

        def make():
            im = ref.library()
            for x in items:
                if x[0] == 'class' and x[1] not in im.globals:
                    im.klass(*x[1:])
            im.finish_classes()
            m = ref.Machine(im)
            for name, things in (('Places', [im.getglobal(im.globals[x[1]]) for x in part]), ('Texts', [m.string(x[2].encode('latin1')) for x in part])):
                a = m.make(im.globals['Array'], len(things)); d = m.data(a)
                for i, v in enumerate(things):
                    im.w(d + 2 * i, v)
                im.setglobal(im.globl(name), a)
            return im
        wrong += session(name, [f'(Places at: {i + 1}) compile: (Texts at: {i + 1}). nil' for i in range(len(part))], make, len(part))
    return wrong


def cards():
    """What it says without a card, and without its library. Then the right card goes in, and ENTER"""
    whole = open(os.path.join(st.places.folder('smalltalk'), 'LIBRARY.IMG'), 'rb').read()
    other = bytearray(whole); other[ref.VERSION] ^= 1
    again = '\r\nIt belongs in the folder TXT, and is in banks/languages/smalltalk\r\nof github.com/robbbates/VMH11. ENTER tries again '
    wrong = 0
    with tempfile.TemporaryDirectory() as tmp:
        empty, plain, full = (os.path.join(tmp, n) for n in ('empty', 'plain', 'full'))
        c = cardfile.Card(); c.format(); c.save(empty)
        open(plain, 'wb').close()
        for i in range(30):                             # the library behind other files, in the third sector of the list
            c.write(b'FILE%d.TXT' % i, b'x' * 600, 'TXT')
        c.write(b'LIBRARY.IMG', whole, 'TXT'); c.save(full)
        for name, card, image, says in (('no card', None, None, 'no card'), ('new card', plain, None, 'card not formatted'), ('no library', empty, None, 'LIBRARY.IMG is not on the card'),
                                        ('another', '', bytes(other), 'LIBRARY.IMG is for another version of this ROM')):
            got = st.keys(b'\r3 + 4\r', card=card, image=image, maxsteps=60_000_000)     # (it waits for ENTER, and the model cannot tell that)
            good = got == (says + again + '\r\n') * 2 + says + again
            print(f'{name:12}' + ('good' if good else f'WRONG: {got!r}')); wrong += not good
        got = st.run(['3 + 4'], card=full)
        good = got == ref_hello() + '> 3 + 4\r\n7\r\n> '
        print('full card   ' + ('good' if good else f'WRONG: {got!r}')); wrong += not good
        line = b'T <- 0. [true] whileTrue: [T <- T + 1. T > 100 ifTrue: [T <- 0]]\r'
        shown = len(ref_hello()) + 2 + len(line) + 1
        got = st.keys(line, timed=[(shown, b'\x03'), (shown + 11, b'3 + 4\r')], maxsteps=40_000_000)
        good = got.endswith('? stopped\r\n> 3 + 4\r\n7\r\n> ')
        print('Ctrl-C      ' + ('good' if good else f'WRONG: {got!r}')); wrong += not good
    return wrong


def nonsense(seed, lines=150):
    """Lines out of the sessions, with words taken out, doubled, moved, or put in from other lines. Most are mistakes, and the ROM must find that out. It reads
    from left to right, and the second opinion makes a tree first: so of a line with two mistakes in it they may name different ones"""
    rng = random.Random(seed)
    good = [line for name in SESSIONS for line in SESSIONS[name] if len(line) < 120 and 'deep:' not in line]
    words = [w for line in good for w in WORDS.findall(line)]
    made = []
    while len(made) < lines:
        w = WORDS.findall(rng.choice(good))
        for _ in range(rng.choice((0, 1, 1, 2, 3))):
            i = rng.randrange(len(w) + 1)
            what = rng.randrange(5)
            if what == 0: del w[i:i + 1]
            elif what == 1: w[i:i] = w[i:i + 1]
            elif what == 2: w.insert(i, rng.choice(words))
            elif what == 3: w[i:i + 1] = [rng.choice(words)]
            else: w[i:i] = [w.pop(rng.randrange(len(w)))] if w else []
        line = ''.join(w).strip()
        if len(line) < 240 and 'while' not in line and 'imesRepeat' not in line and 'compile:' not in line or rng.random() < 0.02 and len(line) < 240:
            made.append(line)
    im = ref.library(base=ref.END - 6000 if seed % 2 else None); s = ref.Session(im)      # (every second one with little memory)
    image, want = im.file(), []
    for line in made:
        want.append(s.line(line))
    got = st.run(made, maxsteps=1_000_000_000, image=image).split('\r\n> ')
    bad, text = 0, ''
    for i, line in enumerate(made):
        g = got[i + 1][len(line) + 2:] if i + 1 < len(got) else 'nothing'
        w = want[i][:-2]
        if re.search(r';\s*(and|or|if\w+|to):|\(\s*\[', line):     # (the second opinion does not take 3 foo; and: [..], and a block in brackets of its own is the same to it as one without)
            continue
        if '? memory is full' in g + w:                # (the ROM keeps the new names of a line with a mistake in it, so its memory is full a little earlier)
            break
        if g != w and not (g[2:] in COMPILES and w[2:] in COMPILES):
            bad += 1
            if bad < 4:
                text += f'    seed {seed}, line {i}: {line!r}\n        it says {g!r}, and not {w!r}\n'
    return text, bad, sum(w.startswith('?') for w in want)


WORDS = re.compile(r"'(?:[^']|'')*'|\w+:?|\s+|\S")
COMPILES = {dict(ref.ERRORS)[e] for e in ('READ', 'UNKNOWN', 'GIVE', 'FRACTION', 'VARS', 'NESTED', 'COUNT', 'BIG', 'LONG')}


def said(job):
    """What a test prints, and how much was wrong"""
    with contextlib.redirect_stdout(io.StringIO()) as out:
        wrong = job[0](*job[1:])
    return out.getvalue(), wrong


def main():
    what = sys.argv[1:] or ['lines', 'methods', 'little', 'card', 'nonsense']
    jobs = [(session, name, lines) for name, lines in SESSIONS.items() if 'lines' in what or name in what]
    for name, path in (('LIBRARY.ST', os.path.join(st.places.folder('smalltalk'), 'LIBRARY.ST')), ('kernel.st', os.path.join(STUDY, 'kernel.st')),
                       ('programs.st', os.path.join(STUDY, 'programs.st'))):
        if 'methods' in what or name in what:
            jobs.append((methods, name, path))
    if 'little' in what:
        for little in (600, 900, 1500, 2500, 6000):
            jobs += [(session, f'{name[:6]} {little}', lines, ref.library, None, little) for name, lines in SESSIONS.items()]
        jobs += [(session, f'{name} {little or ""}', lines, ref.library, None, little) for name, little, lines in HARD]
        jobs += [(spoiled, name, lines, 1) for name, lines in SESSIONS.items()]
        jobs += [(spoiled, name, lines, 1 if name in ('tree', 'pieces', 'arrays', 'names') else 7) for name, _, lines in HARD]
    if 'card' in what:
        jobs.append((cards,))
    harness_vmh11.build()                               # (once, before they all want it)
    wrong = mistakes = 0
    with concurrent.futures.ProcessPoolExecutor() as pool:
        found = pool.map(nonsense, range(200)) if 'nonsense' in what else ()
        for text, bad in pool.map(said, jobs):
            print(text, end='', flush=True); wrong += bad
        for text, bad, n in found:
            print(text, end=''); wrong += bad; mistakes += n
    if 'nonsense' in what:
        print(f'nonsense    {200 * 150:4} lines, {mistakes} of them mistakes')
    print('all good' if not wrong else f'{wrong} wrong')
    return bool(wrong)


if __name__ == '__main__':
    sys.exit(main())
