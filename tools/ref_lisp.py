#!/usr/bin/env python3
"""A small Lisp in Python that does what the ROM's Lisp does, written from docs/lisp.md.

    import ref_lisp
    out = ref_lisp.run(b'(+ 2 3)\\r')       # every byte the ROM would send back: the banner,
                                            # the prompts, what was typed, and what it comes to

tools/test_lisp.py types the same keys at this and at the ROM and compares every byte. So
this follows the ROM in everything a person can see: which argument an error names, what a
closure looks like when it is printed, when a new line is started. It has no limits: it
never runs out of cells or of stack, so what it is compared on must not either.

It does not have the card, the pretty printer, random or key: those have tests of their own.
"""
import os
import sys

import places

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
sys.setrecursionlimit(1000000)


class Symbol:
    def __init__(self, name, code=None, special=False):
        self.name, self.value, self.code, self.special = name, None, code, special      # value None: it has none

    def __repr__(self):
        return self.name


class Cons:
    __slots__ = ('car', 'cdr')

    def __init__(self, car, cdr):
        self.car, self.cdr = car, cdr


class Closure:
    macro = False

    def __init__(self, inside):
        self.inside = inside                # (variables parameters . body)


class Macro(Closure):
    macro = True


class LispError(Exception):
    def __init__(self, message, thing=None, shown=True):
        self.message, self.thing, self.shown = message, thing, shown


class Done(Exception):
    """Nothing is left to type."""


class Frame:
    """(names . (values . the frame outside)), as the ROM keeps it: both are Lisp lists."""
    def __init__(self, names, values, outside):
        self.names, self.values, self.outside = names, values, outside


class Lisp:
    def __init__(self, keys):
        self.keys, self.at = bytes(keys), 0
        self.out = bytearray()
        self.col = 0
        self.symbols = {}
        self.nil = self.intern('nil')
        self.nil.value = self.nil
        self.t = self.intern('t')
        self.line, self.line_at = b'', 0          # the line that was typed, and where reading has got to
        self.text = None                        # the library, while it is being read
        self.depth, self.prompt = 0, False
        self.quotes = True
        for name in ('quote', '.', 'define', 'macro', 'if', 'lambda', 'setq', 'cond', 'let', 'and', 'or', 'progn', 'pp'):
            self.intern(name).special = True
        for name in ('cons car cdr rplaca rplacd eq = atom null not number + - * / mod < > random print princ terpri emit '
                     'read key eval apply save load files delete').split():
            self.intern(name)
        for symbol in self.symbols.values():
            symbol.code = symbol.name if symbol.name not in ('nil', 't', '.') else None
            symbol.value = symbol
        self.quote, self.dot = self.intern('quote'), self.intern('.')

    # ---- symbols and lists
    def intern(self, name):
        if name not in self.symbols:
            symbol = self.symbols[name] = Symbol(name)
            if name.startswith('"'):
                symbol.value = symbol                   # a string's value is itself
        return self.symbols[name]

    def list(self, *things, tail=None):
        result = self.nil if tail is None else tail
        for thing in reversed(things):
            result = Cons(thing, result)
        return result

    def car(self, x):
        if isinstance(x, Cons):
            return x.car
        if x is self.nil:
            return x
        raise LispError(' is not a list', x)

    def cdr(self, x):
        if isinstance(x, Cons):
            return x.cdr
        if x is self.nil:
            return x
        raise LispError(' is not a list', x)

    def name(self, x):
        if not isinstance(x, Symbol) or x is self.nil:
            raise LispError(' is not a name', x)
        return x

    # ---- the screen and the keyboard
    def emit(self, c):
        self.out.append(c)
        if c == 13:
            self.col = 0
        elif c != 10:
            self.col = self.col + 1 & 255

    def say(self, text):
        for c in text.encode('latin-1'):
            self.emit(c)

    def fresh(self):
        if self.col:
            self.say('\r\n')

    def read_line(self):
        """A line from the keyboard, shown as it is typed. The prompt has the number of open brackets."""
        if self.depth:
            self.say(str(self.depth) + '> ')
        elif self.prompt:
            self.say('> ')
        line = bytearray()
        while True:
            if self.at >= len(self.keys):
                raise Done
            c = self.keys[self.at]
            self.at += 1
            if c in (8, 127):
                if line:
                    line.pop()
                    self.say('\b \b')
            elif c == 13 or c == 10 and line:
                break
            elif 32 <= c < 127 and len(line) < 252:
                line.append(c)
                self.emit(c)
        self.say('\r\n')
        self.line, self.line_at = bytes(line) + b'\r', 0

    def getch(self):
        if self.text is not None:
            if self.text:
                c, self.text = self.text[0], self.text[1:]
                return c
            raise EOFError
        if self.line_at >= len(self.line):
            self.read_line()
        self.line_at += 1
        return self.line[self.line_at - 1]

    def peek(self):
        if self.text is not None:
            return self.text[0] if self.text else 0
        return self.line[self.line_at] if self.line_at < len(self.line) else 0

    # ---- read
    def skip(self):
        while True:
            c = self.getch()
            if c < 33:
                continue
            if c != ord(';'):
                return c
            while self.getch() not in (13, 10):
                pass

    def read(self, c=None):
        c = self.skip() if c is None else c
        if c == ord('('):
            self.depth += 1
            things = []
            while True:
                c = self.skip()
                if c == ord(')'):
                    break
                things.append(self.read(c))
            self.depth -= 1
            value = self.nil
            for thing in reversed(things):
                value = self.car(value) if thing is self.dot else Cons(thing, value)
            return value
        if c == ord("'"):
            return self.list(self.quote, self.read())
        if c == ord(')'):
            raise LispError(') without (')
        token = bytearray([c])
        if c == ord('"'):
            while True:
                c = self.getch()
                if c == ord('"'):
                    break
                token.append(c)
                if len(token) > 254:
                    raise LispError('name too long')
        else:
            while self.peek() >= 33 and self.peek() not in b'()':
                token.append(self.getch())
                if len(token) > 254:
                    raise LispError('name too long')
        text = token.decode('latin-1')
        digits = text[1:] if text.startswith('-') else text
        if digits and all('0' <= d <= '9' for d in digits):
            n = 0
            for d in digits:
                n = (n * 10 + int(d)) & 0xFFFF
            if text.startswith('-'):
                n = -n & 0xFFFF
            return n - 65536 if n >= 32768 else n
        return self.intern(text)

    # ---- print
    def pr(self, x):
        if isinstance(x, int):
            self.say(str(x))
        elif isinstance(x, Symbol):
            name, quote = x.name, False
            for ch in name:
                if ch == '"':
                    quote = self.quotes
                    if not quote:
                        continue
                self.say(ch)
            if quote:
                self.say('"')
        elif isinstance(x, Closure):
            self.say('(macro' if x.macro else '(closure')
            self.rest(self.cdr(x.inside))
        else:
            if x.car is self.quote and isinstance(x.cdr, Cons) and x.cdr.cdr is self.nil:
                self.say("'")
                self.pr(x.cdr.car)
                return
            self.say('(')
            self.pr(x.car)
            self.rest(x.cdr)

    def rest(self, x):
        while True:
            if x is self.nil:
                break
            self.say(' ')
            if not isinstance(x, Cons):
                self.say('. ')
                self.pr(x)
                break
            self.pr(x.car)
            x = x.cdr
        self.say(')')

    # ---- eval
    def lookup(self, symbol, env):
        """Where the symbol's value is kept: (a cons, 'car') or (a cons or frame, 'cdr'), or None for its own cell."""
        while isinstance(env, Frame):               # (nil, or None: outside every function)
            names, holder, field = env.names, env, 'values'
            while isinstance(names, Cons):
                values = getattr(holder, field)
                if names.car is symbol:
                    return (values, 'car') if isinstance(values, Cons) else 'missing'
                names = names.cdr
                holder, field = (values, 'cdr') if isinstance(values, Cons) else (None, None)
                if holder is None:                      # the values have run out: every name from here on is nil
                    while isinstance(names, Cons):
                        if names.car is symbol:
                            return 'missing'
                        names = names.cdr
                    if names is symbol and symbol is not self.nil:
                        return 'missing'
                    names = self.nil
                    break
            else:
                if names is symbol and symbol is not self.nil:
                    return (holder, field)
            env = env.outside
        return None

    def value_of(self, symbol, env):
        if symbol is self.nil:
            return symbol
        if symbol.local:
            where = self.lookup(symbol, env)
            if where == 'missing':
                return self.nil
            if where is not None:
                return getattr(where[0], where[1])
        if symbol.value is None:
            raise LispError(' has no value', symbol)
        return symbol.value

    def atom_value(self, e, env):
        return self.value_of(e, env) if isinstance(e, Symbol) else e

    def eval(self, e, env):
        while True:
            if not isinstance(e, Cons):
                return self.atom_value(e, env)
            head, forms = e.car, e.cdr
            f = self.eval(head, env) if isinstance(head, Cons) else self.atom_value(head, env)
            if isinstance(f, Symbol):
                if f.code is None:
                    raise LispError(' is not a function', f)
                if f.special:
                    done = getattr(self, 'special_' + {'quote': 'quote', 'if': 'if'}.get(f.code, f.code))(forms, env)
                    if done[0] == 'value':
                        return done[1]
                    e, env = done[1], done[2]
                    continue
            elif isinstance(f, Macro):
                e = self.call(f, forms)
                continue
            elif not isinstance(f, Closure):
                raise LispError(' is not a function', f)
            args = []
            while forms is not self.nil:
                form, forms = self.car(forms), self.cdr(forms)
                args.append(self.eval(form, env) if isinstance(form, Cons) else self.atom_value(form, env))
            if isinstance(f, Symbol):
                return self.builtin(f, args)
            e, env = self.enter(f, self.list(*args))
            if e is None:
                return self.nil

    def enter(self, f, values):
        """The closure's body as one expression to go on with, and its new frame. None for no body."""
        inside = self.cdr(f.inside)
        env = Frame(self.car(inside), values, self.car(f.inside))
        return self.progn(self.cdr(inside), env)

    def progn(self, forms, env):
        """All but the last form are worked out. The last is handed back, to be gone on with."""
        if forms is self.nil:
            return None, env
        while True:
            form, forms = self.car(forms), self.cdr(forms)
            if forms is self.nil:
                return form, env
            self.eval(form, env)

    def call(self, f, values):
        e, env = self.enter(f, values)
        return self.nil if e is None else self.eval(e, env)

    def tail(self, forms, env):
        e, env = self.progn(forms, env)
        return ('value', self.nil) if e is None else ('go', e, env)

    # ---- the special forms: each gives ('value', v), or ('go', expression, variables) to carry on with
    def special_quote(self, x, env):
        return 'value', self.car(x)

    def special_if(self, x, env):
        test, x = self.car(x), self.cdr(x)
        if self.eval(test, env) is self.nil:
            x = self.cdr(x)
        return 'go', self.car(x), env

    def special_progn(self, x, env):
        return self.tail(x, env)

    def mark(self, x):
        self.name(x).local = True

    def closure(self, x, env, kind):
        names = self.car(x)
        while isinstance(names, Cons):
            self.mark(names.car)
            names = names.cdr
        if names is not self.nil:
            self.mark(names)
        return kind(Cons(env if env is not None else self.nil, x))

    def special_lambda(self, x, env):
        return 'value', self.closure(x, env, Closure)

    def special_macro(self, x, env):
        return 'value', self.closure(x, env, Macro)

    def special_define(self, x, env):
        what, x = self.car(x), self.cdr(x)
        if isinstance(what, Cons):
            name = what.car
            value = self.closure(Cons(what.cdr, x), env, Closure)
        else:
            name = what
            value = self.eval(self.car(x), env)
        self.name(name).value = value
        return 'value', name

    def special_setq(self, x, env):
        name = self.car(x)
        value = self.eval(self.car(self.cdr(x)), env)
        self.name(name)
        where = self.lookup(name, env) if name.local else None
        if where is None:
            name.value = value
        elif where != 'missing':
            setattr(where[0], where[1], value)
        return 'value', value

    def special_cond(self, x, env):
        while x is not self.nil:
            clause, x = self.car(x), self.cdr(x)
            test, body = self.car(clause), self.cdr(clause)
            value = self.eval(test, env)
            if value is not self.nil:
                return ('value', value) if body is self.nil else self.tail(body, env)
        return 'value', self.nil

    def special_and(self, x, env, stop_on_nil=True, start=None):
        value = self.t if start is None else start
        while x is not self.nil:
            form, x = self.car(x), self.cdr(x)
            if x is self.nil:
                return 'go', form, env
            value = self.eval(form, env)
            if (value is self.nil) == stop_on_nil:
                break
        return 'value', value

    def special_or(self, x, env):
        return self.special_and(x, env, False, self.nil)

    def special_let(self, x, env):
        bindings, body = self.car(x), self.cdr(x)
        names, values = [], []
        while bindings is not self.nil:
            binding, bindings = self.car(bindings), self.cdr(bindings)
            name = self.car(binding)
            self.mark(name)
            names.append(name)
            values.append(self.eval(self.car(self.cdr(binding)), env))
        return self.tail(body, Frame(self.list(*names), self.list(*values), env if env is not None else None))

    # ---- the built-in functions
    def number(self, x):
        if not isinstance(x, int):
            raise LispError(' is not a number', x)
        return x

    @staticmethod
    def wrap(n):
        n &= 0xFFFF
        return n - 65536 if n >= 32768 else n

    def truth(self, yes):
        return self.t if yes else self.nil

    def builtin(self, f, args):
        name = f.code
        count = {'terpri': 0, 'read': 0, 'key': 0, 'files': 0}.get(name, 2 if name in ('cons rplaca rplacd eq = + - * / mod < > apply'.split()) else 1)
        if len(args) != count:
            raise LispError(': wrong number of arguments', f)
        x = args[0] if args else None
        y = args[1] if count == 2 else None
        if name == 'cons':
            return Cons(x, y)
        if name == 'car':
            return self.car(x)
        if name == 'cdr':
            return self.cdr(x)
        if name in ('rplaca', 'rplacd'):
            if not isinstance(x, Cons):
                raise LispError(' is not a list', x)
            setattr(x, 'car' if name == 'rplaca' else 'cdr', y)
            return x
        if name in ('eq', '='):
            return self.truth(x is y or isinstance(x, int) and isinstance(y, int) and x == y)
        if name == 'atom':
            return self.truth(not isinstance(x, Cons))
        if name in ('null', 'not'):
            return self.truth(x is self.nil)
        if name == 'number':
            return self.truth(isinstance(x, int))
        if name in ('+', '-', '*'):
            a, b = self.number(x), self.number(y)
            return self.wrap(a + b if name == '+' else a - b if name == '-' else a * b)
        if name in ('/', 'mod'):
            a, b = self.number(x), self.number(y)
            if b == 0:
                raise LispError('division by zero')
            q = abs(a) // abs(b)
            r = abs(a) - q * abs(b)
            return self.wrap(-q if (a < 0) != (b < 0) else q) if name == '/' else self.wrap(-r if a < 0 else r)
        if name == '<':
            return self.truth(self.number(x) < self.number(y))
        if name == '>':
            b, a = self.number(y), self.number(x)       # (the ROM turns the two round, and so asks the second first)
            return self.truth(a > b)
        if name in ('print', 'princ'):
            self.quotes = name == 'print'
            self.pr(x)
            if name == 'print':
                self.say('\r\n')
            return x
        if name == 'terpri':
            self.say('\r\n')
            return self.nil
        if name == 'emit':
            self.emit(self.number(x) & 255)
            return x
        if name == 'read':
            return self.read()
        if name == 'eval':
            return self.eval(x, None)
        if name == 'apply':
            if isinstance(x, Symbol):
                if x.code is None or x.special:
                    args = []
                    while y is not self.nil:            # (the list is gone through before the function is looked at)
                        args.append(self.car(y))
                        y = self.cdr(y)
                    raise LispError(' is not a function', x)
            elif not isinstance(x, Closure) or x.macro:
                args = []
                while y is not self.nil:
                    args.append(self.car(y))
                    y = self.cdr(y)
                raise LispError(' is not a function', x)
            args = []
            while y is not self.nil:
                args.append(self.car(y))
                y = self.cdr(y)
            if isinstance(x, Symbol):
                return self.builtin(x, args)
            return self.call(x, self.list(*args))
        raise NotImplementedError(name)

    # ---- the prompt
    def repl(self):
        while True:
            try:
                self.prompt = True
                e = self.read()
                self.prompt = False
                value = self.eval(e, None)
                if self.text is None:
                    self.fresh()
                    self.quotes = True
                    self.pr(value)
                    self.say('\r\n')
            except LispError as error:
                self.text = None
                self.line, self.line_at, self.depth = b'', 0, 0
                self.fresh()
                self.say('?')
                if error.thing is not None:
                    self.quotes = True
                    self.pr(error.thing)
                self.say(error.message + '\r\n')
            except EOFError:
                self.text = None
                self.line, self.line_at, self.depth = b'', 0, 0

    def boot(self):
        self.say('VMH11 Lisp\r\n')
        self.text = open(os.path.join(places.folder('lisp'), 'PRELUDE.MIN'), 'rb').read()
        try:
            self.repl()
        except Done:
            pass
        return bytes(self.out)


Symbol.local = False


def run(keys):
    return Lisp(keys).boot()


if __name__ == '__main__':
    sys.stdout.write(run(sys.stdin.buffer.read().replace(b'\n', b'\r')).decode('latin-1').replace('\r', ''))
