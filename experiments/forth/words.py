#!/usr/bin/env python3
"""How many steps does a word of the Forth take?      python3 experiments/forth/words.py ['DUP DROP' ...]

It stands in a loop 4 times and 8 times, and the loop goes round 1000 times and 3000 times: so typing, compiling and the loop itself
all fall out. A word that leaves something behind has a DROP after it, and the number is for both."""
import concurrent.futures
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'tools'))
import harness_forth                                                    # noqa: E402

WORDS = ['DUP DROP', 'OVER DROP', 'SWAP', '1 DROP', '5 DROP', '500 DROP', '500 +', '5 +', '1+', 'DUP +', '2DUP 2DROP', 'ROT ROT ROT', '>R R>', 'R@ DROP', 'I DROP', 'V @ DROP', 'DUP V !',
         'V 2@ 2DROP', 'DUP C@ DROP', 'N', 'M', 'DUP 0= DROP', '2DUP < DROP', '2DUP = DROP', '2DUP AND DROP', 'DUP IF THEN', 'DUP 77 * DROP', 'DUP 7 / DROP', '2DUP 7 */ DROP']


def steps(typed):
    harness_forth.run(typed.encode())
    return harness_forth.last['steps']


def word(text):
    setup = '2VARIABLE V 1 1 V 2! : N ; : M N ;'
    turn = []                                       # steps for one turn of the loop, with the word in it 4 times, and 8 times
    for n in (4, 8):
        some, more = [steps(f'{setup} : T >R 1 1 1 R> 0 DO {" ".join([text] * n)} LOOP ; {turns} T\r') for turns in (1000, 3000)]
        turn.append((more - some) / 2000)
    return text, (turn[1] - turn[0]) / 4


if __name__ == '__main__':
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count()) as pool:
        for text, n in pool.map(word, sys.argv[1:] or WORDS):
            print(f'{text:24}{n:7.1f}')
