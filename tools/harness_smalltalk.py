#!/usr/bin/env python3
"""Type at the Smalltalk in smalltalk.bin, on the fast model (tools/model.c), and get back what it prints.

    import harness_smalltalk as st
    screen = st.run(['3 + 4'])              # the screen's lines, from the first prompt on
    python3 tools/harness_smalltalk.py '3 + 4' 'nil foo'

It has an SD card in the slot, with LIBRARY.IM in its folder ST. Another card can be given, as an image file, and None is no card.
Keys come as a person types them: see tools/harness_lisp.py. After a run st.ram is all of its memory, where that was asked for.
"""
import os
import subprocess
import sys
import tempfile

import card as cardfile
import harness_lisp
import places

last = harness_lisp.last            # how the last run went: steps and ended
ram = None


def library_card(path, image=None):
    """A card with the library on it, as a file"""
    c = cardfile.Card()
    c.format()
    c.write(b'LIBRARY.IM', image if image is not None else open(os.path.join(places.folder('smalltalk'), 'LIBRARY.IM'), 'rb').read(), 'ST')
    c.save(path)
    return path


def keys(raw, card='', timed=(), maxsteps=4_000_000_000, memory=False, image=None, after=None):
    """All that is printed for these keys. card = '': one with the library, or with that image. after: a list that gets the card as it is then"""
    global ram
    with tempfile.TemporaryDirectory() as tmp:
        if card == '':
            card = library_card(os.path.join(tmp, 'card.img'), image)
        if memory:
            os.environ.update(MODEL_TRACE=os.path.join(tmp, 'trace'), MODEL_NEXT='disp', MODEL_SHOW='0')
        try:
            out = harness_lisp.run(raw, timed=timed, maxsteps=maxsteps, rom='smalltalk', card=card, card_out=os.path.join(tmp, 'after') if after is not None else None)
            if after is not None:
                after.append(cardfile.Card.load(os.path.join(tmp, 'after')))
        finally:
            for name in ('MODEL_TRACE', 'MODEL_NEXT', 'MODEL_SHOW'):
                os.environ.pop(name, None) if memory else None
        ram = open(os.path.join(tmp, 'trace.ram'), 'rb').read() if memory else None
    return out.decode('latin-1')


def run(lines, **more):
    return keys(''.join(line + '\r' for line in lines).encode('latin-1'), **more)


if __name__ == '__main__':
    print(run(sys.argv[1:], maxsteps=400_000_000).replace('\r', ''))
    print(f'[{last["ended"]}, {last["steps"]:,} steps]')
