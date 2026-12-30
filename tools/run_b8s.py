#!/usr/bin/env python3
"""Run B8Script's own tests on this machine's interpreter.

    python3 tools/run_b8s.py [--clone PATH] [--rom NAME] [-v] [suite] [games] [bench] [loader] [editor] [paste] [utils]

It needs a clone of https://github.com/robbbates/B8Script, by default beside this
repository. Nothing in the clone is changed.

  suite   run_tests.check(): the whole suite, Tiny BASIC, the break key and the events
  games   gamecheck.py's comparison: every game and program, for a while, against ref.py
  bench   the eight speed runs of docs/benchmarks.md: steps, and the time they take
  loader  programs typed at the ROM's loader, with Ctrl-Z after them
  editor  sessions typed at the editor: its keys, reset and power-on, the error report
  paste   text and keys sent at the full speed of the serial line: nothing may be lost
  utils   the four utilities on Ctrl-P, on small programs and on B8Script's own

With none of the four named, it does the suite. The first three put the program text in
RAM and step over the loader, as B8Script's other test hosts do.
"""
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import harness_vmh11                                      # noqa: E402
import places                                             # noqa: E402

MHZ = 7.3728            # the board's oscillator


def find_clone(args):
    if '--clone' in args:
        return args[args.index('--clone') + 1]
    for path in ('../../B8Script', '../../b8script', '../../robbbates/b8script'):
        path = os.path.join(HERE, path)
        if os.path.isdir(path):
            return path
    raise SystemExit('no clone of B8Script found: give its path with --clone')


ROM = 'b8script'        # which build: --rom NAME picks another, from NAME.bin


def make_runner(maxsteps=3_000_000_000):
    def runner(prog, inp, timed=None, x=1):
        run = harness_vmh11.Run(prog, inp, timed=timed or (), maxsteps=maxsteps * x, rom=ROM)
        runner.last = run
        out = run.run()
        runner.steps += run.steps
        return out, run.ended
    runner.steps = 0
    return runner


def suite(verbose):
    import run_tests
    run_tests.CPU_ID['vmh11'] = 7                         # this machine's number, until it is given one
    # The suite's patterns for a data stack overflow want a depth of three digits. This machine's
    # stack is the 64 cells the spec asks for, so its report says D:65: let two digits pass too.
    run_tests.ERRS[:] = [(n, p, i, pat and pat.replace(rb'D:\d{3}:', rb'D:\d{2,3}:')) for n, p, i, pat in run_tests.ERRS]
    runner = make_runner()
    start = time.time()
    plat = harness_vmh11.plat(ROM)
    checked = bool(plat['vcell'] & 1)
    fails = run_tests.check(runner, f'VMH11, {ROM}', 'vmh11', False, checked, harness_vmh11.RETBYTE,
                            games=True, verbose=verbose, plat=plat)
    print(f'({runner.steps:,} steps, {time.time() - start:.0f} seconds)')
    # Every byte from $80 up, outside a string: error X in a checked build, and nothing at all
    # in an unchecked one. ($FF once went astray: its handler's low byte is read from $0200.)
    wrong = []
    for byte in range(0x80, 0x100):
        out, ended = runner(b'1 ' + bytes([byte]) + b' 2#', b'')
        want = b'\r\nErr X @ 1,3\r\nD:1: 1\r\nR:0\r\n' if checked else b'2'
        if out != want or ended != 'exit':
            wrong.append(byte)
    print('bytes from $80 up: ' + ('PASS' if not wrong else 'FAIL at ' + ' '.join(f'${b:02X}' for b in wrong)))
    return fails + len(wrong)


def games(names):
    import gamecheck
    runner = make_runner(maxsteps=60_000_000)      # about what ref.py does in its 300,000 commands
    programs = gamecheck.programs_for([n.upper() for n in names])
    plat = harness_vmh11.plat(ROM)                   # ref.py is given this machine's memory, whatever
    ref = gamecheck.Ref                            #   gamecheck would give it: a checked build's heap
    gamecheck.Ref = lambda prog, inp, **k: ref(prog, inp, **{**k, **plat})     # errors depend on it
    return gamecheck.compare('VMH11', lambda prog, inp, x: runner(prog, inp, x=x), programs,
                             retbyte=harness_vmh11.RETBYTE, checked=bool(harness_vmh11.plat(ROM)['vcell'] & 1))


def bench(clone):
    from ref import Ref
    sys.path.insert(0, os.path.join(clone, '..'))
    TINY = (b'10 FOR I=1 TO 5\r20 PRINT I*I;" ";\r30 NEXT I\r40 PRINT\r50 IF 3>2 THEN PRINT "YES"\r'
            b'60 GOSUB 100\r70 END\r100 PRINT "SUB",RND(1),ABS(-7)\r110 RETURN\rLIST\rRUN\r'
            b'200 LET A=7*(3+4)/2\r210 PRINT A,A-50,-A\rRUN 200\rBYE\r')
    QUBIC = '144 124 441 111 233 312 122 121 141 143 323 414 412 222 241 211 221 231'
    runs = [                                            # run_c.py's BENCH
        ('SIEVE, 1 iteration', 'programs/SIEVE.B8S', b'1\r'),
        ('PI, 100 digits', 'programs/PI.B8S', b'100\r'),
        ('MANDEL', 'programs/MANDEL.B8S', b''),
        ('Tiny BASIC, a short program', 'programs/TINYBAS.B8S', TINY),
        ('Robots, scripted play', 'games/ROBOTS.B8S', b'x' + b' t' * 40 + b'Qn'),
        ('Reversi, scripted play', 'games/REVERSI.B8S',
         b'xyd3f3f5f4h5h7f6g6h4h2g3f8h8d6e8b1h1f1c3a1a3b6d1c6d8a4a5a7c8b8a8n'),
        ('Qubic, scripted play', 'games/QUBIC.B8S', b'n' + b''.join(m.encode() + b'\r' for m in QUBIC.split()) + b'n'),
        ('Tetris, scripted play', 'games/TETRIS.B8S',
         b'x' + b'\0' * 30 + b'a' + b'\0' * 20 + b' ' + b'\0' * 10 + b'ddddd \0' + b'\0' * 9 + b'qn'),
    ]
    wrong = 0
    print(f'| Run | Steps | Seconds at {MHZ:g} MHz |')
    print('|---|---|---|')
    for title, path, inp in runs:
        prog = open(os.path.join(clone, path), 'rb').read()
        want = Ref(prog, inp, retbyte=harness_vmh11.RETBYTE, **harness_vmh11.plat(ROM)).run(4_000_000_000)
        run = harness_vmh11.Run(prog, inp, maxsteps=40_000_000_000, rom=ROM)
        same = run.run() == want
        wrong += not same
        note = '' if same else ' **output differs from ref.py**'
        print(f'| {title}{note} | {run.steps / 1e6:.1f} M | {run.steps / MHZ / 1e6:.1f} |', flush=True)
    return wrong


def loader(clone):
    """Type programs at the loader: the plain one must show '>' and the text, and then the
    program must run. The editor's Ctrl-R does not show the text."""
    from ref import Ref
    cases = [(b'2 3+#', b''), (b'1i! 1( i@# " "$ i@1+:i! 11<)', b''), (b'0?# 9~?a! a@,#', b'Ahello\r'),
             (b' ' * 700 + b'[F :1>( :1-F* 0)] 7F#', b''),
             (open(os.path.join(clone, 'programs', 'SIEVE.B8S'), 'rb').read(), b'1\r')]
    wrong = 0
    editor = 'EDIT' in harness_vmh11.symbols(ROM)     # the editor reads with Ctrl-R, and Ctrl-G runs
    for prog, inp in cases:
        run = harness_vmh11.Run(prog, inp, typed=True, rom=ROM)
        want = Ref(prog, inp, retbyte=harness_vmh11.RETBYTE, **harness_vmh11.plat(ROM)).run(100_000_000)
        want = b'>\r\n>\r\n' + want if editor else b'>' + prog + want
        if run.run() != want or run.ended != 'exit':
            wrong += 1
            print(f'  FAIL loader: {prog[:30]!r}: ended={run.ended}, got {run.out[-40:]!r}')
    print(f'loader: {"PASS" if not wrong else str(wrong) + " FAILED"} ({len(cases)} programs typed in)')
    return wrong


LEFT, RIGHT, RESET = b'\x1b[D', b'\x1b[C', b'\xff'       # the arrow keys, and the reset button (see tools/model.c)
SHOWN = b'\x1b[?25h\r\n'                                 # what the editor prints when a run is over


def stored(text):
    """What Ctrl-R makes of a text: every line end, be it CR, LF or CR LF, is CR LF."""
    return text.replace(b'\r\n', b'\n').replace(b'\r', b'\n').replace(b'\n', b'\r\n')


def type_at_editor(keys, woke=b'', timed=(), maxsteps=3_000_000_000):
    """A session at the editor: what it prints. woke is text that RAM held at power-on."""
    run = harness_vmh11.Run(woke, keys, rom=ROM, maxsteps=maxsteps, typed='keys', woke=bool(woke), timed=timed)
    return run.run()


def editor(clone):
    """Type at the editor: lines in and out, a listing, a run, a line run at once; the keys
    that move in a line; Ctrl-E, Ctrl-W and Ctrl-R; reset and power-on; the error report."""
    checked = bool(harness_vmh11.symbols(ROM)['VFLAGS'] & 1)
    long_line = b'"' + b'0123456789' * 12 + b'12"$'             # 125 characters: the longest that can be edited
    three = b'"first"$\r\n' + long_line + b'\r\n"last"$'         # the last line has no line end
    sessions = [
        # lines go in at their numbers, and the others move down
        (b'1 "A"$\r1 "B"$\r2 "C"$\r\x0c', b'>1 "A"$\r\n>1 "B"$\r\n>2 "C"$\r\n>\r\n1 "B"$\r\n2 "C"$\r\n3 "A"$\r\n>'),
        # a number alone takes a line out; a number past the end adds at the end; a listing from a line
        (b'1 a\r2 b\r3 c\r9 d\r2\r2\x0c', b'>1 a\r\n>2 b\r\n>3 c\r\n>9 d\r\n>2\r\n>2\r\n2 c\r\n3 d\r\n>'),
        # Ctrl-G runs the program, and afterwards the editor is back
        (b'1 [S::*]\r2 7S#\r\x07', b'>1 [S::*]\r\n>2 7S#\r\n>\r\n49\x1b[?25h\r\n>'),
        # a line with no number runs at once, and variables and the stack carry over
        (b' 5x! 2 3\r+x@+#\r', b'> 5x! 2 3\r\n\x1b[?25h\r\n>+x@+#\r\n10\x1b[?25h\r\n>'),
        # Backspace rubs the character out; Esc and Ctrl-C drop the line; Ctrl-N clears the program
        (b'1 zz\rab\x08c\x1bdd\x03\x0e\x0c 7#\r', b'>1 zz\r\n>ab\x08 \x08c\r\n>dd\r\n>\r\n>\r\n> 7#\r\n7\x1b[?25h\r\n>'),
        # Ctrl-R reads text until Ctrl-Z; then it can be listed, changed and run
        (b'\x12" hi"$\r\n5 6*#\r\n\x1a2\r2 " there"$\r\x0c',
         b'>\r\n>2\r\n>2 " there"$\r\n>\r\n1 " hi"$\r\n2 " there"$\r\n>'),
        # a key typed during a listing holds it until the next key
        (b'1 a\r2 b\r\x0c x', b'>1 a\r\n>2 b\r\n>\r\n1 a\r\n2 b\r\n>'),
        # The arrows. Left as far as it goes and one more; a character in the middle and one at the
        # start; right as far as it goes and one more; then on at the end. Ctrl-W shows what was stored
        (b'2 "bd' + LEFT + b'c' + LEFT * 9 + b'1' + RIGHT * 9 + b'e"$\r\x17\x07',
         b'>2 "bd\x08cd\x08' + b'\x08' * 5 + b'12 "bcd' + b'\x08' * 6 + b'2 "bcd' + b'e"$\r\n>\r\n"bcde"$\r\n>\r\nbcde' + SHOWN + b'>'),
        # Delete and Backspace in the middle of a line, and at its start, where they do nothing
        (b'1 abXcd' + LEFT * 2 + b'\x7f' + LEFT * 5 + b'\x08\x7f' + RIGHT * 3 + b'\x08' + b'\r\x17',
         b'>1 abXcd\x08\x08\x08cd \x08\x08\x08' + b'\x08' * 4 + b'1 a\x08bcd \x08\x08\x08\x08\r\n>\r\nbcd\r\n>'),
        # an arrow key is Esc [ and a letter: other letters, and numbers before the letter, do nothing
        (b'1 ab\x1b[A\x1b[1;5Dc\x1b[10~\r\x17', b'>1 ab\x08cb\x08\r\n>\r\nacb\r\n>'),
        # Ctrl-E on the first line, the last (which had no line end) and the longest; on lines that are
        # not there; and left with Esc. Enter puts the line back, and the cursor need not be at its end.
        # The longest line is full: a key is dropped until a character has been taken out.
        (b'\x12' + three + b'\x1a' + b'1\x05' + LEFT * 2 + b'!\r' + b'3\x05\x08\x08\x08t"$' + LEFT * 9 + b'\r'
         + b'2\x05' + LEFT * 2 + b'x\x08y\r' + b'9\x05' + b'0\x05' + b'\x05' + b'1\x05zzz\x1b\x17',
         b'>\r\n>1\r\n>"first"$\x08\x08!"$\x08\x08\r\n'
         + b'>3\r\n>"last"$' + b'\x08 \x08' * 3 + b't"$' + b'\x08' * 7 + b'\r\n'
         + b'>2\r\n>' + long_line + b'\x08\x08' + b'\x08"$ \x08\x08\x08y"$\x08\x08\r\n'
         + b'>9\r\n>0\r\n>\r\n>1\r\n>"first!"$zzz\r\n>\r\n'
         + b'"first!"$\r\n' + long_line[:-3] + b'y"$\r\n"last"$\r\n>'),
        # a line of 126 characters is too long to edit. It says so, and the line is not touched
        (b'\x12a\r\n' + b'x' * 126 + b'\r\nb\r\n\x1a2\x05\x17',
         b'>\r\n>2\r\nToo big\r\n>\r\na\r\n' + b'x' * 126 + b'\r\nb\r\n>'),
        # an edited line may start with a number: it is text, not a line number
        (b'1 a\r2 b\r1\x05' + LEFT + b'7 \r\x17', b'>1 a\r\n>2 b\r\n>1\r\n>a\x087a\x08 a\x08\r\n>\r\n7 a\r\nb\r\n>'),
        # Reset keeps the program: it can be written out, and run
        (b'1 [S::*]\r2 7S#\r' + RESET + b'\x17\x07', b'>1 [S::*]\r\n>2 7S#\r\n>>\r\n[S::*]\r\n7S#\r\n>\r\n49' + SHOWN + b'>'),
        # ...but not text with a byte from $80 up in it,
        (b'\x12ab\x80cd\x1a' + RESET + b'\x17', b'>\r\n>>\r\n>'),
        # nor one that a program has written over
        (b'1 "abc"$\r 200 2049.\r' + RESET + b'\x17', b'>1 "abc"$\r\n> 200 2049.\r\n' + SHOWN + b'>>\r\n>'),
        # Ctrl-R makes every line end CR LF, whatever the terminal sends: CR alone,
        (b'\x12a\rbc\r\rd\r\x1a\x17', b'>\r\n>\r\na\r\nbc\r\n\r\nd\r\n>'),
        # LF alone,
        (b'\x12a\nbc\n\nd\n\x1a\x17', b'>\r\n>\r\na\r\nbc\r\n\r\nd\r\n>'),
        # CR LF,
        (b'\x12a\r\nbc\r\n\r\nd\r\n\x1a\x17', b'>\r\n>\r\na\r\nbc\r\n\r\nd\r\n>'),
        # or a mixture. A last line with no line end is left without one
        (b'\x12a\rb\nc\r\nd\n\re\r\r\nf\x1a\x17',
         b'>\r\n>\r\na\r\nb\r\nc\r\nd\r\n\r\ne\r\n\r\nf>'),
        # text pasted with CR alone is lines to the editor: they list, and one can be edited
        (b'\x12"a"$\r"b"$\r\x1a2\x05' + LEFT + b'c\r\x0c',
         b'>\r\n>2\r\n>"b"$\x08c$\x08\r\n>\r\n1 "a"$\r\n2 "b"c$\r\n>'),
        # the Ctrl-P menu
        (b'\x10', b'>\r\n1 Letters  2 Check  3 Find  4 Monitor\r\n>'),
    ]
    if checked:
        sessions += [
            # the full report: for a typed line the line is 0, and for the program it is counted
            (b' 1 0/\r', b'> 1 0/\r\n\r\nErr Z @ 0,5\r\nD:2: 1 0\r\nR:0\r\n' + SHOWN + b'>'),
            (b'1 "ok"$\r2 5 1( 0/\r\x07', b'>1 "ok"$\r\n>2 5 1( 0/\r\n>\r\nok\r\nErr Z @ 2,7\r\nD:2: 5 0\r\nR:1\r\n' + SHOWN + b'>'),
            (b' 1 2 3 4 5 6 7 8 9 Q\r', b'> 1 2 3 4 5 6 7 8 9 Q\r\n\r\nErr U @ 0,20\r\nD:9: ... 2 3 4 5 6 7 8 9\r\nR:0\r\n' + SHOWN + b'>'),
        ]
    wrong = 0
    for keys, want in sessions:
        got = type_at_editor(keys)
        if got != want:
            wrong += 1
            print(f'  FAIL editor: {keys!r}\n    got {got!r}\n    exp {want!r}')
    # At power-on the program is cleared, even when RAM woke up holding what looks like one
    got = type_at_editor(b'\x17\x0c', woke=b'1 2+#\r\n')
    if got != b'>\r\n>\r\n>':
        wrong += 1
        print(f'  FAIL editor: power-on with text in RAM: got {got!r}')
    # Ctrl-C stops Ctrl-W: here, when five characters of the text have been printed
    text = b'abcdefgh\r\n' * 3
    head = b'>\r\n>\r\n'                                  # (the text is not shown as it comes in)
    got = type_at_editor(b'\x12' + text + b'\x1a\x17', timed=[(len(head) + 5, b'\x03')])
    if got != head + b'abcde\r\n>':
        wrong += 1
        print(f'  FAIL editor: Ctrl-C in Ctrl-W: got {got!r}')
    # A real source, pasted as it comes (LF alone) and as a terminal may send it (CR alone)
    source = open(os.path.join(clone, 'games', 'LIFE.TXT'), 'rb').read()
    for pasted in (source, source.replace(b'\n', b'\r')):
        got = type_at_editor(b'\x12' + pasted + b'\x1a\x17')
        if got != b'>\r\n>\r\n' + stored(source) + b'>':
            wrong += 1
            print(f'  FAIL editor: LIFE.TXT pasted with {pasted[source.index(10):][:1]!r} at its line ends')
    # Save and load back: what Ctrl-W prints, Ctrl-R reads back unchanged
    text = b'[S::*]\r\n"a/;b"$ 7S#\r\n\r\n  1( 0)\r\n'
    saved = type_at_editor(b'\x12' + text + b'\x1a\x17')[len(b'>\r\n>\r\n'):-1]
    again = type_at_editor(b'\x12' + saved + b'\x1a\x17')
    if saved != text or again != b'>\r\n>\r\n' + text + b'>':
        wrong += 1
        print(f'  FAIL editor: save and load back: saved {saved!r}, again {again!r}')
    n = len(sessions) + 5
    print(f'editor: {"PASS" if not wrong else str(wrong) + " FAILED"} ({n} sessions)')
    return wrong


def paste(clone):
    """Paste real sources at the full speed of the line, with no pause, into the model with a
    UART that takes time (model paste). Nothing may be lost, whatever the line ends are."""
    harness_vmh11.build()
    prog_at = harness_vmh11.symbols(ROM)['PROG']
    path = places.rom(ROM + '.bin')
    wrong = 0
    for baud in (9600, 38400, 115200):
        for name in ('LIFE.TXT', 'SUPERTRK.TXT'):
            source = open(os.path.join(clone, 'games', name), 'rb').read()
            for end in (b'\r\n', b'\r', b'\n'):
                pasted = stored(source).replace(b'\r\n', end)
                run = subprocess.run([harness_vmh11.MODEL, 'paste', path, str(prog_at), str(round(MHZ * 1e7 / baud))],
                                     input=pasted + b'\x1a', capture_output=True, check=True)
                if run.stdout.split(b'\0')[0] != stored(source):
                    wrong += 1
                    print(f'  FAIL paste: {name} at {baud} baud, lines end with {end!r}: {run.stderr.decode()} characters lost')
    # Numbered lines pasted at the prompt. The editor puts each one away before it reads the next,
    # which takes longer than the FIFO can cover: this needs the jumpers for flow control. The
    # terminal sends up to 8 more characters after it is told to stop
    lines = [b'"line %d"$ %d 2+#' % (i, i) for i in range(1, 151)]
    keys = [b'\x0e', b''.join(b'%d %s\r' % (i, l) for i, l in enumerate(lines, 1)), b'\x17']
    for baud in (9600, 115200):
        for extra in (0, 8):
            run = subprocess.run([harness_vmh11.MODEL, 'bursts', path, str(round(MHZ * 1e7 / baud)), str(extra)],
                                 input=b''.join(len(k).to_bytes(2, 'big') + k for k in keys), capture_output=True, check=True)
            if not run.stdout.endswith(b'>\r\n' + b''.join(l + b'\r\n' for l in lines) + b'>') or run.stderr != b'0':
                wrong += 1
                print(f'  FAIL paste: 150 numbered lines at {baud} baud, {extra} extra: {run.stderr.decode()} lost')
    # Keys that come all at once: arrow keys at the prompt, and an arrow key and then ten keys
    # into a program that prints each key's number
    program = b'1 1(0?#" "$1)\r'
    keys = [b'\x0e', b'1 abcd\r', b'1\x05', LEFT * 8, b'X\r', b'\x17', program, b'\x07', LEFT, b'ABCDEFGHIJ']
    for baud in (9600, 115200):
        run = subprocess.run([harness_vmh11.MODEL, 'bursts', path, str(round(MHZ * 1e7 / baud))],
                             input=b''.join(len(k).to_bytes(2, 'big') + k for k in keys), capture_output=True, check=True)
        if b'\nXabcd\r' not in run.stdout or not run.stdout.endswith(b'\n27 91 68 65 66 67 68 69 70 71 72 73 74 ') or run.stderr != b'0':
            wrong += 1
            print(f'  FAIL paste: keys at {baud} baud: {run.stderr.decode()} lost, got {run.stdout[-120:]!r}')
    print(f'paste: {"PASS" if not wrong else str(wrong) + " FAILED"} (2 sources, 3 line ends, numbered lines, and keys, 9600 to 115200 baud)')
    return wrong


# ---- the four utilities on Ctrl-P ----

UTILITIES = {1: 'LETTERS', 2: 'CHECK', 3: 'FIND', 4: 'MONITOR'}


def utility_text(n):
    return open(os.path.join(places.folder('b8script'), 'utilities', UTILITIES[n] + '.B8S'), 'rb').read()


def run_utility(n, text, keys=b'', timed=()):
    """Read text in with Ctrl-R, run utility n with some keys, then write the text out with Ctrl-W.
    Returns what the utility printed, and whether the text came out byte for byte as it went in.
    The text must have the line ends that Ctrl-R gives it: see stored()."""
    head = b'>\r\n>%d\r\n' % n
    out = type_at_editor(b'\x12' + text + b'\x1a%d\x10' % n + keys + b'\x17', timed=[(len(head) + k, v) for k, v in timed])
    tail = b'>\r\n' + text + b'>'
    if not out.startswith(head):
        return out, False
    return (out[len(head):-len(tail)], True) if out.endswith(tail) else (out[len(head):], False)


def on_ref(n, text, keys=b''):
    """The same utility on B8Script's reference interpreter: the text at PROG, its NUL, then the utility."""
    from ref import Ref
    plat = harness_vmh11.plat(ROM)
    at = plat['prog_at']
    ref = Ref(utility_text(n), keys, retbyte=harness_vmh11.RETBYTE, **{**plat, 'prog_at': at + len(text) + 1})
    ref.m[at:at + len(text) + 1] = text + b'\0'
    return ref.run(400_000_000)


# What each utility should print, worked out here in Python and not in B8Script.

def place(text, at):
    """The line and column of a place in the text, both from 1."""
    start = text.rfind(b'\n', 0, at) + 1
    return b'%d,%d' % (text.count(b'\n', 0, at) + 1, at - start + 1)


def expect_letters(text):
    """Letters: calls and definitions of each word, uses of each variable."""
    calls, defined, used = {}, {}, {}

    def count(table, c):
        table[c] = table.get(c, 0) + 1
    i = 0
    while i < len(text):
        c = text[i]
        i += 1
        if c == ord('"'):                           # a string: only /x counts in it
            while i < len(text) and text[i] != ord('"'):
                if text[i] == ord('/'):
                    i += 1
                    if i < len(text) and chr(text[i]).islower():
                        count(used, text[i])
                i += 1
            i += 1
        elif c == ord('['):                         # a definition
            if i < len(text):
                count(defined if chr(text[i]).isupper() else used, text[i])
            i += 1
        elif c == ord('`'):                         # a hex load
            while i < len(text) and chr(text[i]) in '0123456789ABCDEFabcdef':
                i += 1
        else:
            count(calls if chr(c).isupper() else used, c)
    words, small = range(ord('A'), ord('Z') + 1), range(ord('a'), ord('z') + 1)

    def row(name, letters, table=None):
        return name + b''.join(b'%c%s ' % (c, b'%d' % table[c] if table else b'') for c in letters)
    return b'\r\n'.join([
        row(b'Words ', [c for c in words if c in calls and c in defined], calls),
        row(b'Undefined ', [c for c in words if c in calls and c not in defined], calls),
        row(b'Unused ', [c for c in words if c in defined and c not in calls]),
        row(b'Free ', [c for c in words if c not in defined and c not in calls]),
        row(b'Vars ', [c for c in small if c in used], used),
        row(b'Free ', [c for c in small if c not in used])]) + SHOWN


def expect_check(text):
    """Check: the first bracket or quote that has no match."""
    wrong, opened, i = None, [], 0
    while i < len(text) and wrong is None:
        c = text[i]
        if c == ord('"'):
            j = i + 1
            while j < len(text) and text[j] != ord('"'):
                j += 2 if text[j] == ord('/') else 1
            if j >= len(text):
                wrong = i
            i = j
        elif c in b'([':
            opened.append(i)
        elif c in b')]':
            if not opened or text[opened.pop()] != {ord(')'): ord('('), ord(']'): ord('[')}[c]:
                wrong = i
        i += 1
    if wrong is None and opened:
        wrong = opened[-1]
    if wrong is None:
        return b'No fault' + SHOWN
    return b'%c unmatched at ' % text[wrong] + place(text, wrong) + SHOWN


def expect_find(text, wanted):
    """Find: the lines that hold the text, with their numbers."""
    out = b'Find? ' + wanted
    for n, line in enumerate(text.split(b'\n')):
        if wanted in line and (line or wanted):
            out += b'\r\n%d ' % (n + 1) + bytes(c for c in line if c > 31)
    return out + SHOWN


def utils(clone):
    """The four utilities: against answers worked out in Python, against the reference interpreter,
    and on B8Script's own games and programs. After each one the program must be as it was."""
    import glob
    import random
    wrong = n = 0

    def check(what, got, want, same=True):
        nonlocal wrong, n
        n += 1
        if got != want or not same:
            wrong += 1
            print(f'  FAIL utils: {what}' + ('' if same else ': THE PROGRAM TEXT CHANGED')
                  + f'\n    got {got[-300:]!r}\n    exp {want[-300:]!r}')

    # each .B8S here is its .TXT, stripped
    strip = os.path.join(clone, 'B8Script-interpreters', 'testing', 'b8strip.py')
    for name in UTILITIES.values():
        base = os.path.join(places.folder('b8script'), 'utilities', name)
        same = subprocess.run([sys.executable, strip, '--same', base + '.TXT', base + '.B8S'], capture_output=True).returncode == 0
        check(f'{name}.B8S is not {name}.TXT stripped', b'', b'', same)

    # Unpacking starts 256 bytes ahead of itself and loses a byte for each pair, so no utility
    # may be packed with as many as 256 of them
    import asm
    source = places.rom('b8script.asm')
    packed = asm.Assembler(open(source).read(), ['CHECKED', 'EDITOR'], folder=os.path.dirname(source)).packed
    most = max(sum(c > 127 for c in text) for text in packed.values())
    check(f'a utility has {most} pairs', b'', b'', most < 256)

    # small programs whose answers are plain to see
    small = b'[A 1x! "/y /M /"q" B] [C `41AF x@ y] A D [z 3] "abc'
    want = (b'Words A1 \r\nUndefined B1 D1 \r\nUnused C \r\nFree E F G H I J K L M N O P Q R S T U V W X Y Z \r\n'
            b'Vars x2 y2 z1 \r\nFree a b c d e f g h i j k l m n o p q r s t u v w ' + SHOWN)
    got, same = run_utility(1, small)
    check('Letters, a small program', got, want, same)
    check('Letters, a small program, in Python', expect_letters(small), want)
    for text, want in [(b'1( 2 [A "x)/"" ] )', b'No fault'), (b'1( 2\r\n [A 3 )', b') unmatched at 2,7'),
                       (b'1 2 )', b') unmatched at 1,5'), (b'1( [ (\r\n  "abc', b'" unmatched at 2,3'),
                       (b'\r\n\r\n  ( "a" ) [B ( ] ', b'] unmatched at 3,16'), (b'( [C ] ', b'( unmatched at 1,1'),
                       (b'"ab/', b'" unmatched at 1,1'), (b'[A (1) "/"]" ] (', b'( unmatched at 1,16')]:
        got, same = run_utility(2, text)
        check(f'Check {text!r}', got, want + SHOWN, same)
        check(f'Check {text!r}, in Python', expect_check(text), want + SHOWN)
    lines = b'1 abc\r\n2 xbcx\r\nbc\r\n\r\nlast b'
    for wanted, want in [(b'bc', b'\r\n1 1 abc\r\n2 2 xbcx\r\n3 bc'), (b'last b', b'\r\n5 last b'), (b'B', b''), (b'', b'\r\n1 1 abc\r\n2 2 xbcx\r\n3 bc\r\n4 \r\n5 last b')]:
        got, same = run_utility(3, lines, wanted + b'\r')
        check(f'Find {wanted!r}', got, b'Find? ' + wanted + want + SHOWN, same)
        check(f'Find {wanted!r}, in Python', expect_find(lines, wanted), b'Find? ' + wanted + want + SHOWN)

    # the Monitor: a range, the next 16, bytes stored (above the program and the monitor), the help
    keys = b'0800.081F\r\rA000: 41 42 7f\r?\r:43\rA000.A002\rA000\rq\r'
    got, same = run_utility(4, b'1 2+#', keys)
    check('Monitor', got, on_ref(4, b'1 2+#', keys) + SHOWN, same)
    check('Monitor shows what it stored', got[got.find(b'A000: 41 42 7F 43'):][:17], b'A000: 41 42 7F 43')

    # B8Script's own games and programs, as they come and with their comments
    random.seed(7)
    files = sorted(glob.glob(os.path.join(clone, 'games', '*.B8S')) + glob.glob(os.path.join(clone, 'programs', '*.B8S')))
    texts = [(os.path.basename(f), open(f, 'rb').read()) for f in files]
    texts += [(name, stored(open(os.path.join(clone, name), 'rb').read()))      # the sources come with LF alone
              for name in ('games/LIFE.TXT', 'games/REVERSI.TXT', 'programs/MON.TXT')]
    for name, text in texts:
        got, same = run_utility(1, text)
        check(f'Letters on {name}', got, expect_letters(text), same)
        got, same = run_utility(2, text)
        check(f'Check on {name}', got, b'No fault' + SHOWN, same)
    for name, text in texts[::5]:                   # and on the reference interpreter
        check(f'Letters on {name}, on ref.py', on_ref(1, text) + SHOWN, expect_letters(text))
    for name, text in texts[:12]:                   # a bracket or a quote taken out, or put in
        marks = [i for i, c in enumerate(text) if c in b'()[]"']
        at = random.choice(marks)
        broken = random.choice([text[:at] + text[at + 1:], text[:at] + b')' + text[at:], text[:at] + b'[' + text[at:]])
        got, same = run_utility(2, broken)
        check(f'Check on {name}, broken at {at}', got, expect_check(broken), same)
    for name, text in texts[-3:]:                   # the sources have lines to find
        for wanted in (b'1(', b'the', b'"' + text[5:12]):
            got, same = run_utility(3, text, wanted + b'\r')
            check(f'Find {wanted!r} in {name}', got, expect_find(text, wanted), same)

    # Ctrl-C gets out of each, with no report, and the program is as it was
    idol = dict(texts)['IDOL.B8S']
    for number, keys, timed, want in [(1, b'', [(0, b'\x03')], b''), (2, b'', [(0, b'\x03')], b''),
                                      (3, b'ab\x03', [], b'Find? ab'), (4, b'A0\x03', [], None)]:
        got, same = run_utility(number, idol, keys, timed)
        check(f'Ctrl-C in utility {number}', got[-len(SHOWN):], SHOWN, same)
        check(f'Ctrl-C in utility {number}: no report', got if b'Err' in got or want is None else got[:-len(SHOWN)], got if want is None else want)

    # a utility that is not there; and a program that leaves no room: it says so, and runs nothing
    got, same = run_utility(5, b'1 2+#')
    check('5 Ctrl-P', got, b'', same)
    big = b'12345a!;\r\n' * 6169 + b'12345'        # its NUL is at $F9FF: the last place that leaves room
    got, same = run_utility(1, big)                 # Letters takes the most room: its text, and 768 bytes of heap
    check('Letters on the biggest program', got, expect_letters(big), same)
    got, same = run_utility(1, big + b'7')
    check('Letters on a program one byte too big', got, b'Too big\r\n', same)

    # afterwards the words and the variables are cleared, the utility's own too
    checked = bool(harness_vmh11.symbols(ROM)['VFLAGS'] & 1)
    got = type_at_editor(b' [X 5#] 7y! X\r2\x10 y@# p@# X\r')
    want = b'> [X 5#] 7y! X\r\n5' + SHOWN + b'>2\r\nNo fault' + SHOWN + b'> y@# p@# X\r\n00'
    want += (b'\r\nErr U @ 0,10\r\nD:0:\r\nR:0\r\n' if checked else b'') + SHOWN + b'>'
    check('words and variables after a utility', got, want)
    print(f'utils: {"PASS" if not wrong else str(wrong) + " FAILED"} ({n} checks)')
    return wrong


if __name__ == '__main__':
    args = sys.argv[1:]
    clone = find_clone(args)
    sys.path.insert(0, os.path.join(clone, 'B8Script-interpreters', 'testing'))
    harness_vmh11.build()
    if '--rom' in args:
        ROM = args[args.index('--rom') + 1]
        args = [a for a in args if a not in ('--rom', ROM)]
    what = [a for a in args if a in ('suite', 'games', 'bench', 'loader', 'editor', 'paste', 'utils')] or ['suite']
    names = [a for a in args if a not in ('suite', 'games', 'bench', 'loader', 'editor', 'paste', 'utils', '-v', '--clone', clone)]
    fails = 0
    if 'suite' in what:
        fails += suite('-v' in args)
    if 'games' in what:
        fails += games(names)
    if 'bench' in what:
        fails += bench(clone)
    if 'loader' in what:
        fails += loader(clone)
    if 'editor' in what:
        fails += editor(clone)
    if 'paste' in what:
        fails += paste(clone)
    if 'utils' in what:
        fails += utils(clone)
    sys.exit(bool(fails))
