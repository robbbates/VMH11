#!/usr/bin/env python3
"""The Smalltalk ROM against a second opinion, tools/ref_smalltalk.py: what they print, and what is in memory afterwards.

    python3 tools/test_smalltalk.py             everything: about a minute
    python3 tools/test_smalltalk.py lines       typed lines only
    python3 tools/test_smalltalk.py methods     all methods of the library, and of tests/kernel.st and tests/programs.st beside it, compiled in the ROM:
                                                every one has to come out as the second opinion has it, to the byte
    python3 tools/test_smalltalk.py little      the typed lines again, and programs that make a lot, with very little memory: so the collector comes all the time,
                                                and what is in memory is still the same to the byte. And that nothing is taken back that is still in use
    python3 tools/test_smalltalk.py editor      keys in the editor for a method, and what the screen has to show then
    python3 tools/test_smalltalk.py long        long numbers, and what Python says to the same sums
    python3 tools/test_smalltalk.py image       memory saved on the card, and power off and on. And CHANGES.ST
    python3 tools/test_smalltalk.py card        no card, a card without the library, and so on
    python3 tools/test_smalltalk.py windows     several processes: what the screen shows in their windows, and where the keys go. (little has their memory)

Everything runs on the fast model, from power-on, with the library read from a card, and every line is typed.
"""
import concurrent.futures
import contextlib
import copy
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
import ref_menus
import ref_smalltalk as ref

SECOND = os.path.join(st.places.folder('smalltalk'), 'tests')          # a second library, which is only here to be compiled

OWN = {0x10, 0x11, 0x18, 0x19, ref.ERRS << 8, (ref.ERRS << 8) + 1} | set(range((ref.VARS << 8) + ref.V['END'] if hasattr(ref, 'V') else 0x162E, (ref.VARS << 8) + 256))     # FREE, which only an image has, where a mistake's text is, and the compiler's table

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
                 "Account compile: '+ x ^balance + x'", 'A + 1', 'Account name', 'Account superclass', 'A class', '3 class', 'nil class', "Object subclass: 'Box' with: 'in'", 'Box new', 'Object subclass: 5', "Object subclass: #Kid with: #(name age)", 'Kid variables', "Object subclass: #Kid with: 7", 'Object subclass: #Kid with: nil', 'Object subclass: #Kid with: #(1 2)', 'Object subclass: #Kid with: #name', 'Kid variables', "3 perform: 'factorial'", '3 perform: #+ with: 4', '3 perform: 7', '3 respondsTo: #foo', "3 respondsTo: 'factorial'", 'Object subclass: #account', 'Object subclass: #Object', 'Account subclass: #Account', 'Saver subclass: #Account', 'Object subclass: #+'],
    'small': ['d', 'd := 3', 'd', 'd <- d + 1. d * 10', 'D', 'D <- 7. d + D', '3 d', 'size <- 9', '#(1 2) size + size', 'n <- 5. [n <- n + 1] value. n', '| n | n <- 1. n', 'n', '[:n | n] value: 2', 'n', 'y + 1. y <- 1', 'z <- z',
              '#(1 2) do: [:e | q <- e]. q', "Object subclass: #Cat with: 'n'", "Cat compile: 'n n isNil ifTrue: [n <- 0]. ^n <- n + 1'", 'c <- Cat new. c n. c n', 'n', "Cat compile: 'wrong ^d'", "Cat compile: 'wrong w <- 3'", 'w',
              'c foo', 'nil <- 3', 'self <- 3', '[:p | p <- 3] value: 2', "Smalltalk line: 'k <- 3. k + 1'", 'k', 'long <- (1 to: 9) collect: [:i | Array new: 90]. long size', 'long at: 3 put: d. (long at: 3) printString size', "#d show. 'D ' asSymbol size", 'a1 <- 1. aa <- 2. a <- 3. a1 + aa + a'],
    'blocks': ['[3] value', '[:x | x * x] value: 9', '[:x :y | x + y] value: 3 value: 4', '[] value', '[:x | ] value: 3', '[:x | x] value', '[3] value: 4', '| a | a', '| a b | a <- 3. b <- a + 1. a * b',
               '| a | a <- 3. [a <- a + 1] value. a', '| a | a <- [:x | [:y | x + y]]. (a value: 3) value: 4', 'B <- [:x | | n | n <- x. [n <- n + 1]] value: 5. B value. B value', '3 < 4 ifTrue: [1]', '4 < 3 ifTrue: [1]',
               '4 < 3 ifTrue: [1] ifFalse: [2]', '3 < 4 ifFalse: [1] ifTrue: [2]', '(3 < 4 and: [4 < 5]) ifTrue: [7]', '(3 < 4 and: [5 < 4]) ifTrue: [7]', '(3 < 4 and: [5 < 4]) ifTrue: [7] ifFalse: [8]',
               '(4 < 3 or: [5 < 4]) ifFalse: [7]', '3 < 4 and: [5]', '4 < 3 and: [5]', '4 < 3 or: [5]', '3 < 4 or: [5]', 'nil isNil ifTrue: [5]', '3 isNil ifFalse: [5]', '3 notNil ifTrue: [5]', '3 ifTrue: [5]', 'nil ifTrue: [5]',
               '| i | i <- 0. [i < 10] whileTrue: [i <- i + 3]. i', '| i | i <- 0. [i >= 10] whileFalse: [i <- i + 3]. i', '| s | s <- 0. 1 to: 10 do: [:i | s <- s + i]. s', '| s | s <- 0. 5 timesRepeat: [s <- s + 2]. s',
               '| b | b <- (1 to: 3) collect: [:i | [i * 10]]. (b at: 2) value', '#(1 2 3) inject: 0 into: [:a :b | a + b]', '((1 to: 20) detect: [:x | x * x > 50])', '(1 to: 10) select: [:x | x even]',
               '3 + (1 < 2 ifTrue: [4] ifFalse: [5])', '3 + ([:x | x ifTrue: [4] ifFalse: [5]] value: true)', "Object subclass: #T with: 'a b'", "T compile: 'up: n #(1 2 3 4) do: [:x | x = n ifTrue: [^x * 10]]. ^0'", 'T new up: 3', 'T new up: 9',
               "T compile: 'set a <- 1. #(1 2 3) do: [:x | a <- a * 2 + x]. ^a'", 'T new set', "T compile: 'later ^[:x | ^x]'", 'T new later value: 3', "T compile: 'keep ^[a isNil ifTrue: [a <- 0]. a <- a + 1]'", 'K <- T new keep. K value. K value. K value',
               "T compile: 'fib: n n < 2 ifTrue: [^n]. ^(self fib: n - 1) + (self fib: n - 2)'", 'T new fib: 10', "T compile: 'deep: n n = 0 ifTrue: [^0]. ^(self deep: n - 1) + 1'", 'T new deep: 20', 'T new deep: 500', '3 + 4'],
    'open': ['3 respondsTo: #Zed', '3 respondsTo: #Array', '3 perform: #Zed', '3 perform: #Array', '3 perform: #Array with: 4', '3 perform: #+ with: 4', 'Array show: #Zed', 'Array show: #sort', 'Array show: #sort:', "Array show: 'do:'", 'Array show: #zork', 'String show: #,', 'True show: #|', 'Collection messages', 'Char messages', "Object subclass: #Account with: 'balance'", 'Account messages',
             "Account compile: 'deposit: n balance <- balance + n'", 'Account show: #deposit:', 'Account messages', 'Account new deposit: 5', "Account compile: 'deposit: n balance isNil ifTrue: [balance <- 0]. balance <- balance + n'",
             'Account show: #deposit:', "Account compile: 'wrong ^zz'", "Account compile: 'sum: a ^a inject: 0 into: [:x :y | x + y]'", "Account new sum: #(1 2 $a)", 'Account new sum: 3', '3 + nil', '#(3 $a) sort', 'nil foo', '[nil foo] value',
             'A <- [:x | x foo]. A value: 3', '#(1 2) do: [:x | nil + x]', '[3 foo] ifError: [:t | t]', '[1 // 0] ifError: [:t | t]', '[3 + 4] ifError: [:t | t]', '[#(1 2) at: 3] ifError: [:t | t size]', '[[1 // 0] ifError: [:t | 2 // 0]] ifError: [:t | t]',
             '[nil foo] ifError: 3', "[self error: 'so'] ifError: [:t | t]", "[Account compile: 'wrong ^zz'] ifError: [:t | t]", '3 foo', "Object compile: 'ever ^self ever'", '3 ever', '[3 ever] ifError: [:t | t]', '3 + 4', '1 // 0',
             "Object compile: 'down: n n = 0 ifTrue: [^self foo]. ^self down: n - 1'", '3 down: 4', '3 down: 100', '[3 down: 100] ifError: [:t | t]', "3 error: 'my own'", "Object compile: 'here ^[^1]'", '3 here value', 'Object show: #here', "Array compile: 'swap ^self'",
             "Object compile: '" + 'long ' + '3 foo. ' * 28 + "'", 'Object show: #long', "Smalltalk note: 'one two'", 'Smalltalk', '(File new find: #nothing)', "Smalltalk open: 'NOTHING'", '<49 nil 0 0 0>', '#(1 2) show: #size',
             "F <- Smalltalk open: 'CHANGES.ST'. F line", 'F line', 'F line', '[F line isNil] whileFalse: []. F next', "Account subclass: #Saver", 'Saver show: #deposit:', '#(1) sort: 3', '(1 to: 30) collect: [:x | Array new: x]', 'Array show: #at:put:'],
    'long': ['20 factorial', '16383 + 1', '16384 - 1', '20000', '-20000', '-16384', '16384', '-16384 - 1', '-16383 - 2', '(-16384) // -1', '-16384 * -1', '128 * 128', '-128 * 128', '-129 * 128', '#(20000 -20000 3)', '100000 // 0', '100000 \\\\ 0', '3 + nil', '30000 + nil',
             'nil + 30000', '20000 foo', '20000.5', '3.', "'-5' asInteger", "'123456789' asInteger", "'' asInteger", '2000000 sqrt', '100 sqrt', '99 sqrt', '0 sqrt', '-4 sqrt', '65535 radix: 16', '-65535 radix: 2', '30000 hash', '30000 = 30000', '30000 = 30001', '30000 == 30000',
             '30000 isKindOf: Integer', '30000 class', '30000 max: 5', '3 max: 30000', '30000 even', '30001 odd', '30000 abs', '-30000 abs', '-30000 sign', '300000 gcd: 120000', '30000 between: 5 and: 40000', '(Set new) add: 30000; add: 30000; add: 3; size', '30000 asChar', '30000 printString size',
             'X <- 16380. [X < 16390] whileTrue: [X <- X + 1]. X', '[X > 16380] whileTrue: [X <- X - 1]. X', '16382 to: 16386 do: [:i | i print. 32 asChar show]. 3', '(16382 to: 16386) collect: [:i | i * i]', 'X <- -16382. [X > -16390] whileTrue: [X <- X - 3]. X', 'X < 30000 ifTrue: [1] ifFalse: [2]',
             "Object compile: 'big ^123456 + 1'", '3 big', '20000 negated', '- 20000', '3 - 20000', '3 -20000', '20000; foo', '0020000', '00005', '16383', '-16383', '(1 to: 300) sum', '40 factorial // 38 factorial', '40 factorial', '10 factorial isPrime', '3 perform: #+ with: 4', '32771 isPrime'],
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
    ('chain', 0, CHAIN + ['L <- Maker new make: 1400', 'L sum', 'Maker new waste: 1500', 'L sum', 'L <- L next. L sum', 'M <- (1 to: 200) collect: [:i | (1 to: 2) collect: [:j | Array new: j]]', 'Maker new waste: 1000', 'L sum', '((M at: 200) at: 2) size', 'L <- nil. M <- nil', 'Maker new waste: 1000', '3 + 4']),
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
    ('digits', 1200, ['A <- (1 to: 12) collect: [:i | Array new: i]'] + [f'{n}. (Array new: {n % 13}) size' for n in range(16384, 16384 + 46 * 257, 257)] + ['A size', 'nil new', '3 perform: #+ with: 4', '#(1 2) sum']),       # (the compiler asks for memory while V has a half number)
    ('names', 3000, ["#n%d" % i for i in range(40)] + ["Object compile: 'm%d: x ^x + %d'" % (i % 5, i) for i in range(30)] + ['3 m2: 4', '#n7', '1 to: 100 do: [:i | Array new: 50]. #n7', '3 m4: 1'] + ['#other%d' % i for i in range(200)] + ['3 + 4', '3 m4: 1', '#n8']),
]


# Several processes. In each line some are begun, and it waits for them: so there is one prompt at the end of it, and the two can be compared
MANY = ["Object subclass: #D with: 'n'",
              "D compile: 'down: n n = 0 ifTrue: [Processor yield. ^0]. ^(self down: n - 1) + 1'",
              "D compile: 'list: n | l | l <- List new. 1 to: n do: [:i | l add: (Array new: i \\\\ 7)]. ^l size'",
              "D compile: 'nest: n by: b ^n = 0 ifTrue: [Processor yield. b value] ifFalse: [self nest: n - 1 by: [n + b value]]'",
              "D compile: 'out: n 1 to: n do: [:i | (i printString , ''-'') show. i \\\\ 3 = 0 ifTrue: [Processor yield]]'",
              'R <- Array new: 5',
              '[R at: 1 put: (D new down: 100)] fork. [R at: 2 put: (D new down: 60)] fork. [R at: 3 put: (D new list: 90)] fork. [R at: 4 put: (D new nest: 30 by: [1])] fork. Processor join. Processor close',
              'R',
              "[D new out: 50] fork: 'a'. [D new out: 100] forkWide: 'b'. [3 foo] fork. [[3 foo] ifError: [:t | R at: 5 put: t]] fork. [D new out: 100. Object foo] fork. Processor join. Processor close",
              'R',
              'Q <- List new. S <- Semaphore new. M <- Semaphore new. M signal. [1 to: 30 do: [:i | M critical: [Q add: i]. S signal]] fork. [1 to: 30 do: [:i | S wait. (Q removeFirst * 2) print]] fork. Processor join. Processor close',
              'Q',
              'S signal',
              'S wait',
              'S wait',
              '3 + 4',
              'X <- [[true] whileTrue: [3 factorial]] fork. Y <- [Semaphore new wait] newProcess. Y resume. Processor. X suspend. Processor yield. Processor print. X resume. X terminate. Y terminate. Y resume. Processor join. Processor close',
              'X',
              '3 foo',
              'Processor',
              'Processor close',
              '[3] value']
HARD += [('many', 0, MANY), ('many', 9000, MANY), ('many', 7500, MANY), ('many', 5500, MANY)]


def reference(im, lines, card=None):
    """The screen, as the second opinion has it"""
    s = ref.Session(im, card)
    out = [ref_hello(), s.said]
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


def screen(out, cells=False):
    """What a terminal of 24 lines shows in the end, and where its cursor is. cells: each line as a list, with a ~ before what is dark"""
    dark = ''
    blank = lambda: [' '] * 80
    lines, r, c, i = [blank() for _ in range(24)], 0, 0, 0
    while i < len(out):
        m = re.compile(r'\x1b\[\??(\d*)(?:;(\d*))?([HJKLMhlm])').match(out, i)
        if not m and out[i] == '\x1b' and len(out) - i < 9: break                 # (the run ended in the middle of it)
        i = m.end() if m else i + 1
        if m:
            if m[3] == 'm': dark = '~' if m[1] == '7' else ''
            if m[3] == 'H': r, c = int(m[1]) - 1, int(m[2]) - 1
            if m[3] == 'K': lines[r][c:] = [' '] * (80 - c)
            if m[3] == 'J': lines = [blank() for _ in range(24)]
            if m[3] == 'M': lines = lines[:r] + lines[r + 1:] + [blank()]         # (a line goes, and those below it move up)
            if m[3] == 'L': lines = lines[:r] + [blank()] + lines[r:23]
        elif out[i - 1] == '\r': c = 0
        elif out[i - 1] == '\b': c -= 1
        elif out[i - 1] != '\n':
            if c == 80: r, c = r + 1, 0
            if r == 24: lines, r = lines[1:] + [blank()], 23
            lines[r][c] = dark * cells + out[i - 1]; c += 1
        elif r < 23: r += 1
        else: lines = lines[1:] + [blank()]
    return lines if cells else [''.join(line).rstrip() for line in lines], (r, c)


EDIT_MENUS = [('File', [('S', 'Save, and leave', '^S', 'save'), ('L', 'Leave it as it was', '', 'leave')]),
              ('Edit', [('U', 'Undo', '^Z', 'undo'), ('R', 'Redo', '^Y', 'redo'), ('X', 'Cut', '^X', 'cut'), ('C', 'Copy', '^C', 'copy'), ('V', 'Paste', '^V', 'paste'), ('K', 'Mark from here', '^K', 'mark')]),
              ('Search', [('T', 'Top', '^T', 'top'), ('B', 'Bottom', '^B', 'bottom')])]
EDIT_KEYS = {'up': '\x1b[A', 'down': '\x1b[B', 'right': '\x1b[C', 'left': '\x1b[D', 'home': '\x1b[H', 'end': '\x1b[F', 'pgup': '\x1b[5~', 'pgdn': '\x1b[6~', 'del': '\x1b[3~', 'back': '\x7f', 'enter': '\r', 'tab': '\t',
             'esc': '\x1b', 'undo': '\x1a', 'redo': '\x19', 'cut': '\x18', 'copy': '\x03', 'paste': '\x16', 'mark': '\x0b', 'top': '\x14', 'bottom': '\x02', 'redraw': '\x0c', 'nothing': '\x1b[15~'}


class Method:
    """The editor for methods once more: a text, a cursor and a mark"""

    def __init__(self, cls, text, at):
        self.says, self.text, self.at, self.mark, self.clip, self.lines = f'{cls}   Esc menu', text, at, None, None, False
        self.ready = self.says
        self.top = self.side = 0
        self.steps, self.now, self.on = [], 0, False        # a step: what the text was before, and what it is after, with the cursor's places. And: came it or did it go, where, and how much
        self.menus = ref_menus.Menus(EDIT_MENUS)
        self.place()

    def place(self):
        row, col = self.text[:self.at].count('\n'), self.at - (self.text.rfind('\n', 0, self.at) + 1)
        if row < self.top or row > self.top + 22 or col < self.side or col > self.side + 78:
            self.top = min(self.top, row) if row <= self.top + 22 else row - 22
            self.side = 0 if col < 79 else col - 40
        return row - self.top, col - self.side

    def change(self, at, gone, new, typed=False):
        """gone letters go at this place, or new ones come"""
        before, self.text = self.text, self.text[:at] + new + self.text[at + gone:]
        came = bool(new)
        del self.steps[self.now:]
        last = self.steps[-1] if self.steps else None
        if typed and self.on and last and last['came'] == came:
            last.update(text=self.text, end=at + len(new)) if came else last.update(text=self.text, at=min(last['at'], at), size=last['size'] + gone)
        else:
            if len(self.steps) == 64: del self.steps[:16]
            self.steps.append({'came': came, 'before': before, 'text': self.text, 'at': at, 'end': at + len(new), 'size': gone})
        self.now = len(self.steps)
        self.at = at + len(new)

    def type(self, c):
        if len(self.text) > 2000 - 9: self.says = 'Too long. Make two methods of it'; return
        self.mark = None
        self.change(self.at, 0, c, True)
        self.on = c != '\n'
        self.place()

    def key(self, k):
        if self.menus.open:
            k = self.menus.key(k)
            if k is None: return
            self.says = self.ready
            if k == 'esc': return
        text, at = self.text, self.at
        start, end = text.rfind('\n', 0, at) + 1, (text + '\n').index('\n', at)
        if len(k) == 1: self.type(k)
        elif k == 'enter': self.type('\n')
        elif k == 'tab': [self.type(' ') for _ in range(4)]
        elif k in ('back', 'del'):
            if self.mark is not None: self.copy(False, True)
            elif 0 <= at - (k == 'back') < len(text): self.change(at - (k == 'back'), 1, '', True); self.on = True
        else:
            self.on = False
            if k == 'esc': self.menus.begin()
            elif k == 'left': self.at = max(at - 1, 0)
            elif k == 'right': self.at = min(at + 1, len(text))
            elif k == 'home': self.at = start
            elif k == 'end': self.at = end
            elif k in ('up', 'down', 'pgup', 'pgdn'):
                for _ in range(22 if k in ('pgup', 'pgdn') else 1): self.line(k in ('down', 'pgdn'))
            elif k != 'nothing':
                self.says = self.ready
                if k == 'mark': self.mark = at if self.mark is None else None
                elif k in ('cut', 'copy'): self.copy(True, k == 'cut')
                elif k == 'paste': self.paste()
                elif k == 'top': self.at = 0
                elif k == 'bottom': self.at = len(text)
                elif k in ('undo', 'redo'): self.again(k == 'redo')
        self.place()

    def line(self, down):
        text, at = self.text, self.at
        start, end = text.rfind('\n', 0, at) + 1, (text + '\n').index('\n', at)
        col = at - start
        if down: self.at = min(end + 1 + col, (text + '\n').index('\n', end + 1)) if end < len(text) else end
        elif start: self.at = min(text.rfind('\n', 0, start - 1) + 1 + col, start - 1)

    def copy(self, keep, go):
        line = self.mark is None
        a, b = (self.text.rfind('\n', 0, self.at) + 1, min((self.text + '\n').index('\n', self.at) + 1, len(self.text))) if line else sorted((self.mark, self.at))
        self.mark = None
        if a == b: return
        if keep: self.lines, self.clip = line, self.text[a:b] + '\n' * (line and self.text[b - 1] != '\n')
        if go: self.change(a, b - a, '')

    def paste(self):
        self.mark = None
        if not self.clip: return
        if len(self.clip) + len(self.text) > 2000 - 8: self.says = 'Too long. Make two methods of it'; return
        self.change(self.text.rfind('\n', 0, self.at) + 1 if self.lines else self.at, 0, self.clip)

    def again(self, on):
        self.mark = None
        if self.now == (len(self.steps) if on else 0): return
        if not on: self.now -= 1
        s = self.steps[self.now]
        self.text = s['text'] if on else s['before']
        self.at = s['end'] if on and s['came'] else s['at'] if on or s['came'] else s['at'] + s['size']
        if on: self.now += 1

    def screen(self):
        """24 lines of cells, with a ~ before what is dark, and where the cursor is"""
        cursor = self.place()
        lo, hi = sorted((self.at if self.mark is None else self.mark, self.at))
        rows, p = [], 0
        for line in self.text.split('\n'):
            rows.append([('~' if lo <= p + i < hi else '') + c for i, c in enumerate(line)][self.side:self.side + 79]); p += len(line) + 1
        rows = [(row + [' '] * 80)[:80] for row in (rows[self.top:] + [[]] * 23)[:23]] + [['~' + c for c in ' ' + self.says.ljust(78)] + [' ']]
        return self.menus.over(rows) if self.menus.open else (rows, cursor)


def edited(first, keys):
    """What is printed if the keys come when the editor's screen is there. (A Ctrl-C before that stops it, as it does with anything)"""
    out = st.keys(first.encode())
    return st.keys(first.encode(), timed=[(len(out), keys.encode())])


def editor(seed):
    """Keys in the editor for a method, and in its menus: a second one in Python says what has to be on the screen"""
    rng = random.Random(seed)
    cls, name = (('Object', 'nothing'), ('Array', 'sort:'), ('Collection', 'print'), ('Dictionary', 'grow'), ('Editor', 'getKey'))[seed % 5]
    im = ref.library(); im.file()
    text = next((im.textfile[(im.mem[at + 3] << 9) + (im.mem[at + 4] | (im.mem[at + 5] & 1) << 8) - im.free:] for at, t in im.texts if t.split('\n')[0].strip().startswith(name) and im.names[im.mem[at]] == cls), None)
    text = text.split(b'\r\n|')[0].decode() .replace('\r\n', '\n').replace('\t', '    ') + '\n' if text else name
    ed, some = Method(cls, text, 0 if text != name else len(text)), []
    for _ in range(rng.choice((3, 20, 60, 90))):
        some += rng.choice([['up'], ['down'], ['down'], ['down'], ['right'], ['left'], ['home'], ['end'], ['end'], ['pgup'], ['pgdn'], ['del'], ['back', 'back'], ['enter'], ['tab'], ['x'], [*'foo: '], ["'"], [*'[:a | '], ['y'] * 50,
                            ['undo'], ['undo', 'undo', 'redo'], ['redo'], ['cut'], ['copy'], ['paste'], ['mark'], ['mark', 'down', 'right'], ['top'], ['bottom'], ['redraw'], ['nothing'], ['mark', 'bottom', 'copy', 'paste', 'paste'],
                            ['esc'], ['esc', 'esc'], ['esc', *'eu'], ['esc', *'ek'], ['esc', *'sb'], ['esc', 'right', 'down', 'enter'], ['esc', 'left', 'left', 'up'], ['esc', 'e', 'down', 'down', 'enter'], ['x', 'undo'] * 70 if seed % 8 == 3 else ['x', 'home'] * 9])
    typed = was = ''
    for k in some:
        if ed.menus.open:                                   # (not to the end of it: kept() does that)
            at, line = ed.menus.at, ed.menus.line
            if at == 0 and k in ('enter', 's', 'l') and not (k == 's' and ed.menus.open == 'menu'): k = 'right'
        if k == '[' and was == 'esc': k = 'x'                # (Esc and [ with nothing between them are the start of an arrow)
        was = k
        ed.key(k); typed += EDIT_KEYS.get(k, k)
    want, at = ed.screen()
    got, cursor = screen(edited(f'{cls} edit: #{name}\r', typed), True)
    good = got == want and cursor == at
    print(f'editor {seed:3}   {cls} {name:12}{len(some):5} keys: ' + ('good' if good else 'WRONG'))
    if not good:
        print(f'    the cursor is at {cursor}, and not at {at}')
        for g, w in zip(got, want):
            if g != w: print(f'    {"".join(g).rstrip()!r}\n    {"".join(w).rstrip()!r}')
        print('   ', some[-30:])
    return not good


def kept():
    """The editor to its end: a mistake and where the cursor stands then, a method that is kept, and one that is not"""
    wrong, down = 0, '\x1b[B'
    for what, keys, lines, cursor in (
            ('a mistake', 'Array edit: #sort\r' + down + '^zz + 1.\r\x13', {0: 'sort', 1: '^zz + 1.', 23: ' unknown name'}, (1, 3)),
            ('kept', "Array edit: #twice\r\r  ^self , self\x13#(1 2) twice\rArray show: #twice\r", {16: 'Array', 17: '> #(1 2) twice', 18: 'Array (1 2 1 2 )', 20: 'twice', 21: '  ^self , self', 22: 'Array', 23: '>'}, (23, 2)),
            ('kept by the menu', "Array edit: #twice\r\r  ^self , self\x1bfs#(1 2) twice\rArray show: #twice\r", {16: 'Array', 17: '> #(1 2) twice', 18: 'Array (1 2 1 2 )', 20: 'twice', 21: '  ^self , self', 22: 'Array', 23: '>'}, (23, 2)),
            ('left', 'Array edit: #sort\r' + down + '^3.\x1bl#(2 1) sort\r', {20: 'Array', 21: '> #(2 1) sort', 22: 'Array (1 2 )', 23: '>'}, (23, 2)),
            ('Ctrl-C stops things again after it', 'Array edit: #sort\r3.\x1bl[true] whileTrue: []\r\x03', {21: '> [true] whileTrue: []', 22: '? stopped', 23: '>'}, (23, 2)),
            ('taken to another method', 'Array edit: #sort\r\x0b' + down * 2 + '\x03\x1blArray edit: #other\r\r\x16', {0: 'other', 1: 'sort', 2: '    ^self sort: [:a :b | a < b]'}, None)):
        first, more = keys.split('\r', 1)
        got, at = screen(edited(first + '\r', more))
        good = cursor in (at, None) and all(got[i] == line for i, line in lines.items())
        print(f'editor       {what}: ' + ('good' if good else f'WRONG: {at} {got}')); wrong += not good
    return wrong


def longs(seed, lines=150):
    """Sums with long numbers. What has to come out is what Python's own numbers say: the second opinion runs the same class Long, so it could be wrong in the same way"""
    rng = random.Random(seed)
    some = lambda: rng.choice((1, 1, 1, -1)) * rng.choice((rng.randrange(200), rng.randrange(16300, 16500), 16384, 16383, 100 ** rng.randrange(1, 9), 100 ** rng.randrange(1, 9) - 1, rng.randrange(10 ** rng.randrange(1, 25)), rng.randrange(10 ** 5)))
    typed, want = [], []
    say = lambda x: str(x).lower() if isinstance(x, bool) else str(x)
    while len(typed) < lines:
        a, b, c = some(), some(), rng.randrange(3)
        if c == 2 and b: a = b * some() + rng.choice((0, 0, 1, -1, b - 1))      # (an answer that comes out even, or nearly)
        op, f = rng.choice((('+', int.__add__), ('-', int.__sub__), ('*', int.__mul__), ('//', int.__floordiv__), ('//', int.__floordiv__), ('\\\\', int.__mod__), ('\\\\', int.__mod__),
                            ('<', int.__lt__), ('>', int.__gt__), ('<=', int.__le__), ('>=', int.__ge__), ('=', int.__eq__)))
        if b == 0 and op in ('//', '\\\\'): continue
        r = f(a, b)
        if rng.randrange(2) and isinstance(r, bool): typed.append(f'{a} {op} {b} ifTrue: [1] ifFalse: [2]'); want.append('1' if r else '2')
        elif rng.randrange(2) and isinstance(r, bool): typed.append(f'A <- {a}. A {op} A'); want.append(say(f(a, a)))
        elif rng.randrange(3) == 0 and 0 <= b < 128: typed.append(f'A <- {a}. A <- A {op} {b}. A'); want.append(say(r))
        else: typed.append(f'{a} {op} {b}'); want.append(say(r))
    got = st.run(typed, maxsteps=4_000_000_000).split('\r\n> ')
    wrong = 0
    for i, (line, w) in enumerate(zip(typed, want)):
        g = got[i + 1][len(line) + 2:] if i + 1 < len(got) else None
        if g != w:
            wrong += 1
            if wrong < 4: print(f'    {line}: it says {g!r}, and not {w!r}')
    print(f'long {seed:3}     {lines:4} sums, {st.last["steps"]:13,} steps: ' + ('good' if not wrong else 'WRONG'))
    return wrong


def used(card):
    """What a card's files have in them. (What lies in a sector behind a file's end may be anything)"""
    return {(name, card.read(name, 'ST')) for _, name, _ in card.files('ST') if not name.endswith(b'.IM') or name == b'LIBRARY.IM'}


def power(name, *parts, make=ref.library):
    """Lines, power off, power on, and more lines, on the same card. The memory that was saved is looked at as it is after the next power-on. In place of a
    part's lines there can be a function that does something to the card"""
    im = make()                                     # the second opinion's card, and the ROM's
    mine = cardfile.Card(); mine.format(); mine.write(b'LIBRARY.IM', im.file(), 'ST')
    its, bad, steps = copy.deepcopy(mine), [], 0
    for n, lines in enumerate(parts):
        if callable(lines):
            lines(mine); lines(its)
            continue
        im = make()
        want, after = reference(im, lines, mine), []
        with tempfile.TemporaryDirectory() as tmp:
            its.save(os.path.join(tmp, 'card'))
            got = st.run(lines, memory=True, card=os.path.join(tmp, 'card'), after=after, maxsteps=2_000_000_000)
        its = after[0]; steps += st.last['steps']
        if got != want:
            w, g = want.split('\r\n'), got.split('\r\n')
            i = next((i for i, (a, b) in enumerate(zip(w, g)) if a != b), min(len(w), len(g)) - 1)
            bad.append(f'part {n + 1}, after {w[i - 1]!r}: it says {g[i]!r}, and not {w[i]!r}'); break
        d = differences(st.ram, im)
        if d:
            bad.append(f'part {n + 1}: memory is not the same at {len(d)} places, from ${d[0]:04X} on')
        if used(its) != used(mine):
            bad.append(f'part {n + 1}: the card is not the same')
        text = changes([line for part in parts[:n + 1] if not callable(part) for line in part])
        if name == 'changes' and its.read(b'CHANGES.ST', 'ST') != text:
            bad.append(f'part {n + 1}: CHANGES.ST is not what it has to be')
    print(f'{name:12}{len(parts):4} parts, {steps:13,} steps: ' + ('good' if not bad else 'WRONG'))
    for b in bad:
        print('    ' + b)
    return len(bad)


def changes(lines):
    """What CHANGES.ST has to be after these lines. This does not use the library, as the second opinion does: what is wrong in there would be wrong in both"""
    out = ''
    for line in lines:
        m = re.fullmatch(r"(\w+) (subclass|compile): (?:#(\w+)(?: with: )?)?(?:'(.*)')?", line)
        if m and m[2] == 'subclass': out += f'Class {m[3]} {m[1]} {m[4] or ""}\r\n'
        if m and m[2] == 'compile': out += f"Methods {m[1]}\r\n" + m[4].replace("''", "'") + '\r\n]\r\n'
    return out.encode()


BANK = ["Object subclass: #Account with: 'balance'", "Account compile: 'balance ^balance'", "Account compile: 'deposit: n balance isNil ifTrue: [balance <- 0]. balance <- balance + n'", 'A <- Account new', 'A deposit: 70', 'A balance']
LOOK = ['A balance', 'A deposit: 5. A balance', 'Account show: #deposit:', 'Array show: #sort']
MORE = """* made on another computer
Class Dog Object name age
Methods Dog
\tname
\t\t^name
|
\tname: aString
\t\t"a remark"
\t\tname <- aString
|
\twrong
\t\t^zork
|
\tbark\t| s |
\t\ts <- ''.
\t\t3 timesRepeat: [s <- s , 'wuff '].
\t\t^s
]
Methods Integer
\tdogs
\t\t^(1 to: self) collect: [:i | Dog new name: i printString]
]
""".replace('\n', '\r\n').encode()


def older(card):
    """BANK.IM as if another kind of ROM had saved it"""
    at = next(n for n, name, _ in card.files('ST') if name == b'BANK.IM') * 256 + (cardfile.FOLDERS['ST'] << 16)
    data = bytearray(card.get(at)); data[ref.FITS] ^= 1; card.put(at, bytes(data))


def newer(card):
    """LIBRARY.IM as if its texts were others than when BANK.IM was saved"""
    at = next(n for n, name, _ in card.files('ST') if name == b'LIBRARY.IM') * 256 + (cardfile.FOLDERS['ST'] << 16)
    data = bytearray(card.get(at)); data[ref.TEXTSUM] ^= 1; card.put(at, bytes(data))


def more(card):
    card.write(b'MORE.ST', MORE, 'ST')


def powers():
    """The jobs for the images and the card's files"""
    rng = random.Random(1)
    many = [rng.choice(('Array', 'Object')) + f" compile: 'm{i} ^" + "''" + 'x' * rng.choice((3, 40, 90, 115, 120, 121, 122)) + "'''" for i in range(60)]
    return [(power, 'saved', BANK + ["Smalltalk save: 'BANK'", 'A deposit: 5. A balance'], LOOK + ["Account compile: 'half ^balance // 2'", 'A half', '(1 to: 20) collect: [:x | Array new: 200]. 3', "Smalltalk load: 'BANK.IM'", 'A balance', 'A half',
                             'A deposit: 1. (1 to: 60) do: [:x | Array new: 300]. A balance', "Smalltalk save: 'BANK2'"], LOOK + ['Smalltalk library'], LOOK, ["Smalltalk load: 'BANK2.IM'", 'A balance', "Smalltalk load: 'BANK3.IM'", "Smalltalk load: 'IMAGE.TXT'"]),
            (power, 'again', BANK + ["Smalltalk save: 'BANK'"], ['A deposit: 5', "Smalltalk save: 'bank'"], ['A balance', "L <- (1 to: 90) collect: [:x | x printString , 'abc']", "[Smalltalk save: 'BANK'. 1 // 0] ifError: [:t | t]"], ['A balance. (L at: 90)', '1 // 0', '(1 to: 100) do: [:x | Array new: 300]. L']),
            (power, 'older', BANK + ["Smalltalk save: 'BANK'"], older, ['A', "Smalltalk read: 'CHANGES.ST'", 'A <- Account new. A deposit: 3. A balance', 'Account show: #deposit:', "Smalltalk save: 'BANK'"], LOOK),
            (power, 'newer', BANK + ["Smalltalk save: 'BANK'"], newer, LOOK),
            (power, 'read', ['3'], more, ["Smalltalk read: 'MORE.ST'", '(Dog new name: #Rex) name', 'Dog new bark', 'Dog show: #bark', '4 dogs size', 'Dog messages', "Smalltalk read: 'NOT.ST'"], ["Smalltalk read: 'CHANGES.ST'", 'Dog new bark', 'Dog show: #name:']),
            (power, 'changes', BANK[:3] + many[:7], many[7:20], many[20:])]


def held():
    """Ctrl-C at power-on: the library alone, and no image"""
    after = []
    st.run(["B <- 12345", "Smalltalk save: 'B'"], after=after)
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, 'card'); after[0].save(path)
        for what, timed, says in (('nothing', (), '12345'), ('Ctrl-C', [(12, b'\x03')], 'nil')):
            out = st.keys(b'B\r', card=path, timed=timed)
            good = out.endswith(f'> B\r\n{says}\r\n> ')
            print(f'at power-on, {what}: ' + ('good' if good else f'WRONG {out!r}'))
            if not good: return 1
    return 0


PROMPT = '- prompt.  Ctrl-O: another window.  Ctrl-C: stop ------------------------------'
COUNT = "[N <- 0. [true] whileTrue: [N <- N + 1. N print. 300 timesRepeat: []]] fork: 'counting'\r"
ASK = "[[true] whileTrue: [(Transcript ask: 'your name? ') print]] fork: 'asking'\r"
WINDOWS = {                                         # keys, each lot of them when the screen has been quiet for a while. And what has to be in some lines then, from column 1, 41 or 1 on
    'two': (['[1 to: 9 do: [:i | i print]] fork\r', "[(1 to: 30) print. 3 foo] fork: 'b'\r", '3 + 4\r', 'Processor\r'],
            {1: '- process 2 (ended) ------------------- - b (ended) ---------------------------', 2: '4                                       Interval (1 2 3 4 5 6 7 8 9 10 11 12 13', 3: '5                                        14 15 16 17 18 19 20 21 22 23 24 25 26',
             4: '6                                        27 28 29 30 )', 5: '7                                       ? 3 does not understand #foo', 7: '9', 17: PROMPT, 20: '> 3 + 4', 21: '7', 22: '> Processor', 23: '1  prompt.  Ctrl-O: another window.  Ctrl-C: stop  runs', 24: '> _'}),
    'keys': ([ASK, '3 + 4\r', '\x0f', 'Rob\x7fxb\r', '\x0f', '5 + 6\r', '\x0f', '\x03', '7 + 8\r'],
             {1: '- asking (ended) ----------------------', 2: 'your name? Roxb', 3: "'Roxb'", 4: 'your name?  stopped', 17: PROMPT, 18: '> 3 + 4', 19: '7', 20: '> 5 + 6', 21: '11', 22: '> 7 + 8', 23: '15', 24: '> _'}),
    'editor': (['[1 to: 5 do: [:i | i print]] fork\r', 'Array edit: #foo\r', '\r ^self\x13', '#(1 2) foo\r'],
               {1: '- process 2 (ended) -------------------', 2: '1', 6: '5', 17: PROMPT, 19: '> Array edit: #foo', 20: 'Array', 21: '> #(1 2) foo', 22: 'Array (1 2 )', 23: '> _'}),
    'full': (['L <- List new. [[true] whileTrue: [L add: (Array new: 1000)]] fork\r', '3 + 4\r', 'L <- nil. 20 factorial\r', "Object compile: 'ever ^self ever'\r", '3 ever\r'],
             {2: '? memory is full, or in pieces that are', 3: ' too small', 17: PROMPT, 18: '  Object ever', 23: '  ...', 24: '> _'}),
    'wide': (["[1 to: 9 do: [:i | i print]] forkWide: 'wide'\r", '[4] fork. [5] fork. [6] fork\r', '[[true] whileTrue: [4]] fork\r', '\x0f', '\x03', '3 + 4\r'],
             {1: '- process 5 (ended) ------------------- - process 6 (ended) -------------------', 9: '- process 3 (ended) ------------------- - process 4 (ended) -------------------', 24: '> _'}),
    'close': ([COUNT, 'Processor close\r', '3 + 4\r'], {22: '> 3 + 4', 23: '7', 24: '>'}),
}


def windows(name):
    """What a terminal shows in the end. Nothing of this looks at the second opinion"""
    lots, want = WINDOWS[name]
    first, timed, shown = lots[0].encode(), [], 0
    for i in range(len(lots)):
        if i: timed.append((shown, lots[i].encode()))
        out = st.keys(first, timed=timed, maxsteps=40_000_000 + 16_000_000 * i)
        shown = len(out)
    return see(name, out, want)


def see(name, out, want):
    got = screen(out)[0]
    bad = [(row, got[row - 1], line) for row, line in want.items() if got[row - 1] != line]
    print(f'window {name:8} {len(out):7} characters: ' + ('good' if not bad else 'WRONG'))
    for row, g, w in bad:
        print(f'    row {row}: {g!r}, and not {w!r}')
    return len(bad)


def asleep():
    """An image that is saved while others run. After the power-on they go on where they were"""
    after = []
    st.keys((COUNT + ASK + "Smalltalk save: 'IT'\r").encode(), maxsteps=160_000_000, after=after)
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, 'card'); after[0].save(path)
        shown = len(st.keys(b'', card=path, maxsteps=60_000_000))
        out = st.keys(b'', card=path, timed=[(shown, b'5 + 6\r')], maxsteps=100_000_000)
    counted = [int(n) for n in re.findall(r'\x1b\[\d\d;01H(\d+) ', out)]
    wrong = see('image', out, {1: '- counting ---------------------------- - asking ------------------------------', 17: PROMPT, 23: '11', 24: '> _'})
    if not (counted and max(counted) > 50):
        print('    it does not count any more'); wrong += 1
    return wrong


def programs():
    """The two programs for step 7, read from the card and run. And that reading a file works at all: here the right answers are written down"""
    wrong = 0
    with tempfile.TemporaryDirectory() as tmp:
        path = st.library_card(os.path.join(tmp, 'card'))
        c = cardfile.Card.load(path); more(c)
        c.write(b'UNIX.ST', MORE.replace(b'\r\n', b'\n'), 'ST')
        for name in ('PHIL.ST', 'ANTS.ST'):
            c.write(name.encode(), open(os.path.join(st.places.folder('smalltalk'), 'programs', name), 'rb').read().replace(b'\n', b'\r\n'), 'ST')
        c.save(path)
        for name in ('MORE.ST', 'UNIX.ST'):             # (the second one has 10 alone at the end of its lines)
            got = st.run([f"Smalltalk read: '{name}'", 'Dog new bark', '(Dog new name: #Rex) name', '4 dogs size'], card=path)
            good = "unknown name" in got and got.endswith("> Dog new bark\r\n'wuff wuff wuff '\r\n> (Dog new name: #Rex) name\r\n#Rex\r\n> 4 dogs size\r\n4\r\n> ")
            print(f'reading {name}: ' + ('good' if good else f'WRONG {got!r}')); wrong += not good
        rng = random.Random(3)                          # lines of a file, against Python's: some empty, some longer than a sector, and some that end at a sector's border
        for end in ('\r\n', '\n'):
            text = ''
            for i in range(40):
                room = 512 - len(text) % 512
                n = rng.choice((0, 1, rng.randrange(90), rng.randrange(700), max(0, room - len(end)), max(0, room - 1), room))
                text += ''.join(rng.choice('abc |]x') for _ in range(n)) + end
            text += rng.choice(('', 'the last one'))
            c.write(b'LINES.TXT', text.encode(), 'ST'); c.save(path)
            got = st.run(["F := Smalltalk open: 'LINES.TXT'. [(L := F line) isNil] whileFalse: ['<' show. L show. '>' show. 13 asChar show. 10 asChar show]"], card=path)
            want = text.split(end) if text.split(end)[-1] else text.split(end)[:-1]
            good = [line[1:-1] for line in got.split('\r\n') if line.startswith('<')] == want
            print(f'{len(want)} lines of a file that end in {end.encode()}: ' + ('good' if good else 'WRONG')); wrong += not good
        out = st.keys(b"Smalltalk read: 'PHIL.ST'\r[DiningPhilosophers new diners: 5 dine: 2] fork: 'philosophers'\r", card=path, maxsteps=160_000_000)
        wrong += see('PHIL.ST', out, {1: '- philosophers (ended) ----------------', 7: 'All have eaten.'})
        crumbs = []
        for steps in (70, 700):
            out = st.keys(b"Smalltalk read: 'ANTS.ST'\r[Meadow new ants: 12] forkWide: 'ants'\r", card=path, maxsteps=steps * 1_000_000)
            field = [line.ljust(79) for line in screen(out)[0][1:8]]
            crumbs.append((sum(a == b != ' ' for line in field for a, b in zip(line, line[1:])), sum(line.count('.') + line.count('@') for line in field)))
        (few, before), (many, after) = crumbs
        good = many > few * 2 and abs(before - after) < 4
        out = st.keys(b"Smalltalk read: 'ANTS.ST'\r[Prairie new ants: 20] forkTall: 'fussy'\r1 + 1\r", card=path, maxsteps=1_000_000_000)
        now = screen(out)[0]
        field = [line.ljust(79) for line in now[1:16]]
        lie = {(r, c) for r in range(15) for c in range(79) if field[r][c] == '.'}
        alone = sum(not any(((r + i) % 15, (c + k) % 79) in lie for i in (-1, 0, 1) for k in (-1, 0, 1) if i or k) for r, c in lie)
        tall = now[0].startswith('- fussy -') and now[16].startswith('- prompt') and '2' in now[17:] and all(any(line.strip() for line in field[i:i + 4]) for i in (0, 4, 8, 11))
        print(f'ANTS.ST, the fussy ones on 15 lines: {len(lie)} crumbs lie there, {alone} of them alone: ' + ('good' if tall and alone < 6 else f'WRONG {now}')); wrong += not (tall and alone < 6)
        print(f'ANTS.ST: {few} crumbs that touch another one, and {many} later: ' + ('good' if good else f'WRONG {crumbs}')); wrong += not good
    return wrong


def session(name, lines, make=ref.library, want_methods=None, little=0):
    """little: only so many bytes of memory"""
    if little:
        make = functools.partial(ref.library, base=ref.END - little)
        lines = [line.replace(' compile:', ' translate:').replace(' subclass:', ' derive:') for line in lines]       # (a sector of the card has no room there)
    im = make()
    before = im.count['methods']
    want = reference(im, lines)
    after = []
    got = st.run(lines, memory=True, image=make().file(), maxsteps=3_000_000_000, after=after)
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
        if used(after[0]) != used(im.card):
            bad.append('the card is not the same')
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
    text = open(path, encoding='latin1').read()
    if name == 'kernel.st':                             # (it has a Process and a Semaphore too, with other variables in them)
        text = text.replace('Process', 'OldProcess').replace('Semaphore', 'OldSemaphore')
    items = ref.filein(text)
    # (>> is one operator here. kernel.st takes it for two > behind a primitive in a primitive, once)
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
        wrong += session(name, [f'(Places at: {i + 1}) translate: (Texts at: {i + 1}). nil' for i in range(len(part))], make, len(part))
    return wrong


def cards():
    """What it says without a card, and without its library. Then the right card goes in, and ENTER"""
    whole = open(os.path.join(st.places.folder('smalltalk'), 'LIBRARY.IM'), 'rb').read()
    other = bytearray(whole); other[ref.VERSION] ^= 1
    again = '\r\nIt belongs in the folder ST, and is in banks/languages/smalltalk\r\nof github.com/robbbates/VMH11. ENTER tries again '
    wrong = 0
    with tempfile.TemporaryDirectory() as tmp:
        empty, plain, full = (os.path.join(tmp, n) for n in ('empty', 'plain', 'full'))
        c = cardfile.Card(); c.format(); c.save(empty)
        open(plain, 'wb').close()
        for i in range(30):                             # the library behind other files, in the third sector of the list
            c.write(b'FILE%d.TXT' % i, b'x' * 600, 'ST')
        c.write(b'LIBRARY.IM', whole, 'ST'); c.save(full)
        for name, card, image, says in (('no card', None, None, 'no card'), ('new card', plain, None, 'no folder ST on the card. FORMAT.BAS, for BASIC, makes it and leaves the others'), ('no library', empty, None, 'LIBRARY.IM is not on the card'),
                                        ('another', '', bytes(other), 'LIBRARY.IM is for another version of this ROM')):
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
    good = [line for name in SESSIONS for line in SESSIONS[name] if len(line) < 120 and 'deep:' not in line and '<49' not in line]      # (that one is only for who knows what they are doing: it writes over anything)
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
        if re.search(r'radix|\d{3,}\D*factorial|factorial.*factorial|\d{6}', line):      # (2020 factorial is right now, but it takes minutes. And a base of 1 or of 99 is nobody's)
            continue
        if len(line) < 240 and 'while' not in line and 'imesRepeat' not in line and 'compile:' not in line or rng.random() < 0.02 and len(line) < 240:
            made.append(line)
    im = ref.library(base=ref.END - 6000 if seed % 2 else None)      # (every second one with little memory)
    image, s, want = im.file(), ref.Session(im), []
    # d <- (3 has a mistake in it, but the ROM has made the name d when it sees that, and the second opinion has not. So such lines come last, and there a name
    # may be known to the ROM alone
    first, last = [], []
    for line in made:
        says = s.line(line)
        if says[2:-2] in COMPILES and re.search(r'\b[a-z]\w*\s*(<-|:=)', line):
            last.append(line)
        else:
            first.append(line); want.append(says)
    made = first + last
    want += [s.line(line) for line in last]
    got = st.run(made, maxsteps=1_000_000_000, image=image).split('\r\n> ')
    bad, text = 0, ''
    for i, line in enumerate(made):
        g = got[i + 1][len(line) + 2:] if i + 1 < len(got) else 'nothing'
        w = want[i][:-2]
        if re.search(r';\s*(and|or|if\w+|to):|\(\s*\[', line):     # (the second opinion does not take 3 foo; and: [..], and a block in brackets of its own is the same to it as one without)
            continue
        if '? memory is full' in g + w:                # (the ROM keeps the new names of a line with a mistake in it, so its memory is full a little earlier)
            break
        if i >= len(first) and w == '? unknown name':
            continue
        if g != w and not (g[2:] in COMPILES and w[2:] in COMPILES):
            bad += 1
            if bad < 4:
                text += f'    seed {seed}, line {i}: {line!r}\n        it says {g!r}, and not {w!r}\n'
    return text, bad, sum(w.startswith('?') for w in want)


WORDS = re.compile(r"'(?:[^']|'')*'|\w+:?|\s+|\S")
COMPILES = {dict(ref.ERRORS)[e] for e in ('READ', 'UNKNOWN', 'GIVE', 'FRACTION', 'VARS', 'NESTED', 'COUNT', 'LONG')}


def said(job):
    """What a test prints, and how much was wrong"""
    with contextlib.redirect_stdout(io.StringIO()) as out:
        wrong = job[0](*job[1:])
    return out.getvalue(), wrong


def main():
    what = sys.argv[1:] or ['lines', 'methods', 'little', 'editor', 'image', 'card', 'nonsense', 'windows']
    jobs = [(session, name, lines) for name, lines in SESSIONS.items() if 'lines' in what or name in what]
    for name, path in (('LIBRARY.ST', os.path.join(st.places.folder('smalltalk'), 'LIBRARY.ST')), ('kernel.st', os.path.join(SECOND, 'kernel.st')),
                       ('programs.st', os.path.join(SECOND, 'programs.st'))):
        if 'methods' in what or name in what:
            jobs.append((methods, name, path))
    if 'little' in what:
        for little in (760, 1060, 1500, 2500, 6000):
            jobs += [(session, f'{name[:6]} {little}', lines, ref.library, None, little) for name, lines in SESSIONS.items()]
        jobs += [(session, f'{name} {little or ""}', lines, ref.library, None, little) for name, little, lines in HARD]
        jobs += [(spoiled, name, lines, 1) for name, lines in SESSIONS.items()]
        jobs += [(spoiled, name, lines, 1 if name in ('tree', 'pieces', 'arrays', 'names', 'digits') else 7) for name, _, lines in HARD]
    if 'editor' in what:
        jobs += [(editor, seed) for seed in range(60)] + [(kept,)]
    if 'windows' in what:
        jobs += [(windows, name) for name in WINDOWS] + [(asleep,), (programs,)]
    if 'long' in what or 'lines' in what:
        jobs += [(longs, seed) for seed in range(8)]
    if 'image' in what:
        jobs += powers() + [(held,)]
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
