#!/usr/bin/env python3
"""Talk to any ROM as a person at a terminal does, on the fast model: type, wait for what it says, type again, press RESET.

    import harness_talk
    vmh11 = harness_talk.Talk('basic', card='CARD.IMG')     # switched on. No card: leave it out
    vmh11.wait('OK\\r\\n')                                    # what came, up to there. NotSaid if it never does
    vmh11.type('PRINT 2+3\\r')
    print(vmh11.quiet())                                    # what came until nothing more did
    vmh11.reset()                                           # RAM stays as it is
    vmh11.end()

It needs to know nothing about the ROM: no address in it, no prompt. Here the UART takes its time, as the chip does, both ways, and
everything is counted in the machine's own seconds. `model talk` in tools/model.c does the work.
"""
import os
import subprocess

import harness_vmh11
import places

CLOCK = 7_372_800


class NotSaid(Exception):
    pass


class Talk:
    def __init__(self, rom, card=None, card_out=None, options=None, seed=1):
        harness_vmh11.build()
        env = dict(os.environ, MODEL_SEED=str(seed), **harness_vmh11.watched(rom))
        for name in ('MODEL_CARD', 'MODEL_CARD_OUT', 'MODEL_CARD_OPTS'):
            env.pop(name, None)
        if card is not None:
            env['MODEL_CARD'] = str(card)
        if card_out:
            env['MODEL_CARD_OUT'] = str(card_out)
        if options:
            env['MODEL_CARD_OPTS'] = options
        self.model = subprocess.Popen([harness_vmh11.model_for(rom), 'talk', places.rom(rom + '.bin')], stdin=subprocess.PIPE,
                                      stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env)
        self.steps = self.lost = 0
        self.said = b''                     # everything, since power-on

    def order(self, line):
        self.model.stdin.write(line.encode() + b'\n')
        self.model.stdin.flush()
        answer = self.model.stdout.readline().split()
        if not answer:
            raise RuntimeError('the model has stopped: ' + self.model.stderr.read().decode()[-500:])
        self.steps, self.lost = int(answer[1]), int(answer[2])
        new = b'' if answer[3] == b'-' else bytes.fromhex(answer[3].decode())
        self.said += new
        return answer[0] == b'yes', new

    def type(self, keys):
        """Send these with no gaps. What the ROM says meanwhile is in the next answer's text too."""
        keys = keys.encode('latin-1') if isinstance(keys, str) else bytes(keys)
        if keys:
            self.before = self.order('type 0 0 ' + keys.hex())[1]
        return self

    before = b''

    def _all(self, new):
        new, self.before = self.before + new, b''
        return new

    def wait(self, text, seconds=20):
        text = text.encode('latin-1') if isinstance(text, str) else bytes(text)
        if text in self.before:             # it came while the last key was still on its way
            return self._all(b'')
        # (it may have come in part while the keys were on their way: then the end of it comes now, and that must do)
        ok, new = self.order(f'wait {int(seconds * CLOCK)} {text.hex()}') if not self.before else self._look(text, seconds)
        new = self._all(new)
        if not ok:
            raise NotSaid(f'{text!r} did not come in {seconds} s. This did: {new[-600:]!r}')
        return new

    def _look(self, text, seconds):
        new, limit = b'', self.steps + int(seconds * CLOCK)
        while self.steps < limit:
            new += self.order(f'quiet 20000 20000')[1]
            if text in self.before + new:
                return True, new
        return False, new

    def quiet(self, seconds=0.3, most=60):
        """Until nothing has come for that long."""
        return self._all(self.order(f'quiet {int(seconds * CLOCK)} {int(most * CLOCK)}')[1])

    def reset(self):
        self.order('reset')
        self.before = b''

    @property
    def seconds(self):
        return self.steps / CLOCK

    def end(self):
        """Switch off. Gives what the model found wrong: a list of lines."""
        self.model.stdin.close()
        errors = self.model.stderr.read().decode()
        self.model.wait()
        wrong = [line for line in errors.split('\n') if line.startswith(('fault:', 'card:'))]
        if self.lost:
            wrong.append(f'{self.lost} characters were lost')
        return wrong
