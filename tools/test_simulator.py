#!/usr/bin/env python3
"""The simulator page's machine (simulator/machine.js) against tools/model.c.

    python3 tools/test_simulator.py             (needs node and a C compiler)

1. Random bytes as ROM, RAM and typed keys: PC, MAR, A and the carry are the same after
   every instruction, and each takes the same number of steps.
2. The real ROM: a program is read in, run, listed and written out over the timed UART.
   Both send the same characters and lose none.
3. The card: a program is saved on each one's SD card, the card is listed, and the program
   is loaded and written out, in B8Script, in BASIC and in Lisp. Both send the same characters
   and leave the same card, and neither card finds anything wrong. And the page's own way with a card's files, for its
   buttons, makes and reads the same cards as tools/card.py.
4. CP/M, from the card that tools/build_cpm.py makes (it needs a clone of B8Script beside
   this repository, or --clone): it starts, lists drive A:, and copies a program to drive B:
   with PIP. Both send the same characters and leave the same card. Then the page's way
   with CP/M's drives, against tools/card.py: files of every size on and off, by its
   buttons' own routines, leave the same card byte for byte.
   And the same in ROM bank 9, on the Z80: BBC BASIC, and a copy.
5. Zork, from a card with the three stories: the first is picked from the list, played for a
   few moves, saved, played on and restored. Both send the same characters and leave the
   same card. And the page's way with a file of more than 64K, whose length has a third byte.
6. The p-System: a program is typed in its editor, compiled and run. Both send the same characters and
   leave the same card. Then the page's way with its volumes, against tools/psystem.py.
7. FLEX on the 6809, from its drives on the card: it starts, lists drive 0, and copies a command to drive 1.
   Both send the same characters and leave the same card. Then the page's way with FLEX's disks, against
   tools/flexdisk.py: files on and off, a new disk, and an image whose track 0 is short, byte for byte.
8. The KIM-1 with the panel, and with none: a program is keyed in, stepped, run and stopped, and Lunar Lander comes off the card.
   After each key both show the same digits, and send the same characters. And the page's TM1638 finds each fault that the model's does.
9. The PDP-11: programs/devices.s, our own disk, tries every device, and a word of it goes to drive 1 and back. If you have fetched MINI-UNIX for
   tools/test_pdp11.py, it starts too, and a file is written. Both send the same characters and leave the same card.
10. The PDP-8: OS/8 starts from the disk of this repository, a line is typed faster than it is read, a program is assembled and runs, and a file
   is copied. Both send the same characters and leave the same card. And keys that come when nobody asks: a key that no program wants does not
   stand in the way of Ctrl-C, Ctrl-S holds and Ctrl-Q goes on, and of 40 lines that come at the line's full speed none is lost.

    python3 tools/test_simulator.py random      only the random bytes: every instruction, and none of our programs
    python3 tools/test_simulator.py pascal      only the p-System
    python3 tools/test_simulator.py flex        only FLEX
    python3 tools/test_simulator.py kim1        only the KIM-1
    python3 tools/test_simulator.py pdp11       only the PDP-11
    python3 tools/test_simulator.py pdp8        only the PDP-8
    python3 tools/test_simulator.py apple1      only the Apple 1. And zork: only Zork, cpm65: only CP/M-65
"""
import base64
import json
import os
import random
import re
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_cpm                                        # noqa: E402
import build_flex                                       # noqa: E402
import build_simulator                                  # noqa: E402
import build_kim1                                       # noqa: E402
import card as cardfile                                 # noqa: E402
import flexdisk                                         # noqa: E402
import kim1 as kim1_                                    # noqa: E402
import places                                             # noqa: E402
import os8                                              # noqa: E402
import rk05                                             # noqa: E402
import steps as steps_                                  # noqa: E402
import test_pdp11                                       # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
STEPS = 60_000

TRACE = '''
const fs = require('fs'), { Machine } = require(process.argv[2]);
const [rom, ram, steps, typed, mar, a, cy] = process.argv.slice(3);
const m = new Machine();
m.rom.set(fs.readFileSync(rom)); m.ram.set(fs.readFileSync(ram));
m.mar = +mar; m.a = +a; m.cy = +cy;
const keys = [...typed].map(c => c.charCodeAt(0)); let at = 0;     // the keyboard as model.c trace has it
let lcr = 0;                                                        // (the line control register reads back)
m.uartRead = r => r === 5 ? 0x20 | (at < keys.length) : r === 3 ? lcr : r === 0 && at < keys.length ? keys[at++] : 0;
m.uartWrite = (r, v) => { if (r === 3) lcr = v; };
let out = '';
while (m.steps < +steps) {
  m.run(m.steps + 1);
  out += `${m.steps} ${m.pc} ${m.mar} ${m.a} ${m.cy}\\n`;
}
fs.writeSync(1, out);
'''
TALK = '''
const fs = require('fs'), { Machine } = require(process.argv[2]);
const m = new Machine(); m.rom.set(fs.readFileSync(process.argv[3]));
for (let i = 0; i < 65536; i++) m.ram[i] = Math.random() * 256;
m.run(900000); m.out = [];
const t = process.hrtime.bigint(), from = m.steps;
m.send(fs.readFileSync(0));
let sent = 0, quiet = m.steps;
while (m.steps < quiet + 2e6) { m.run(m.steps + 1000); if (m.unsent() || m.out.length !== sent) { sent = m.out.length; quiet = m.steps; } }
const s = Number(process.hrtime.bigint() - t) / 1e9;
fs.writeSync(2, `${m.lost} ${Math.round((m.steps - from) / s / 7372800)}`);
fs.writeFileSync(1, Buffer.from(m.out));
'''
# An image has 960 MB, nearly all zeros: they are looked at a megabyte at a time, and written as a hole
IMAGES = '''
function load(card, path) {
  const f = require('fs').openSync(path), part = Buffer.alloc(1 << 20), none = Buffer.alloc(1 << 20);
  card.sectors.clear();
  for (let n = 0, got; (got = require('fs').readSync(f, part, 0, part.length, n * 512)) > 0; n += 2048) if (!part.subarray(0, got).equals(none.subarray(0, got))) card.more(part.subarray(0, got), n);
  card.power(); require('fs').closeSync(f);
}
function store(card, path) {
  const f = require('fs').openSync(path, 'w'); let end = 0;
  for (const [n, d] of card.sectors) if (d.some(b => b)) { require('fs').writeSync(f, d, 0, 512, n * 512); end = Math.max(end, n + 1); }
  require('fs').ftruncateSync(f, end * 512); require('fs').closeSync(f);
}
'''
CARD = '''
const fs = require('fs'), { Machine, Card } = require(process.argv[2]);
const m = new Machine(); m.rom.set(fs.readFileSync(process.argv[3]));
load(m.card, process.argv[4]);
for (let i = 0; i < 65536; i++) m.ram[i] = Math.random() * 256;
m.run(900000); m.out = [];
m.send(fs.readFileSync(0));
let sent = 0, quiet = m.steps;
while (m.steps < quiet + 6e7) { m.run(m.steps + 1000); if (m.unsent() || m.out.length !== sent) { sent = m.out.length; quiet = m.steps; } }
store(m.card, process.argv[5]);
const c = new Card();                   // and the page's buttons: a card from tools/card.py, with a file added and one taken off
load(c, process.argv[6]);
const said = c.files().map(f => `${f.name} ${f.length} ${Buffer.from(c.read(f.name)).toString('latin1').length}`).join(',');
const no = [c.write('TOOLONGANAME.B8S', [1]), c.write('', [1])].filter(x => x).length;
c.write('NEW.BAS', Buffer.from('10 REM\\r\\n')); c.remove('B.TXT'); c.write('A.B8S', Buffer.alloc(1024, 65));
store(c, process.argv[7]);
fs.writeSync(2, `${m.lost}|${m.card.wrong.join(';')}|${said}|${no}`);
fs.writeFileSync(1, Buffer.from(m.out));
'''
CPM = '''
const fs = require('fs'), { Machine, Card, CPM_FIRST } = require(process.argv[2]);
const m = new Machine(); m.rom.set(fs.readFileSync(process.argv[3]));
load(m.card, process.argv[4]);
for (let i = 0; i < 65536; i++) m.ram[i] = Math.random() * 256;
m.run(900000);
const bursts = fs.readFileSync(0);       // as model.c bursts takes them: two bytes of length, and the keys
for (let at = 0; at < bursts.length; at += 2 + bursts.readUInt16BE(at)) {
  m.send(bursts.subarray(at + 2, at + 2 + bursts.readUInt16BE(at)));
  let sent = m.out.length, quiet = m.steps;
  while (m.steps < quiet + 6e7 + 12800) { m.run(m.steps + 1); if (m.unsent() || m.out.length !== sent) { sent = m.out.length; quiet = m.steps; } }
}
store(m.card, process.argv[5]);
// and the page's buttons: files on to CP/M's drives and off them, as tools/card.py does it
const c = new Card(); load(c, process.argv[4]);
const said = [c.hasCpm(), c.cpmFormatted(0), c.cpmFiles(0).length, c.cpmFree(0).blocks, c.cpmFree(1).entries];
const pip = c.cpmTake(0, 'PIP.COM'), hello = c.cpmTake(0, 'HELLO.ASM');
const no = [c.cpmAdd(1, 'TOOLONGNAME.TXT', pip), c.cpmAdd(1, 'A.B.C', pip), c.cpmAdd(1, 'A?.TXT', pip)].filter(x => x).length;
c.cpmAdd(1, 'pip2.com', pip); c.cpmAdd(1, 'Hello.asm', hello); c.cpmAdd(2, 'NOTES.TXT', Buffer.from('a line\\nanother\\r\\nno end'));
c.cpmAdd(4, 'BIG.BIN', Buffer.alloc(100001, 7)); c.cpmAdd(4, 'EMPTY.TXT', Buffer.alloc(0)); c.cpmAdd(4, 'EXACT.BIN', Buffer.alloc(32768, 9)); c.cpmAdd(4, '12:EXACT.BIN', Buffer.alloc(300, 8)); c.cpmAdd(4, '3:GONE.BIN', pip); c.cpmRemove(4, '3:GONE.BIN');
c.cpmAdd(0, 'B8S.COM', pip); c.cpmRemove(0, 'DDT.COM'); c.cpmRemove(4, 'NOSUCH.TXT');
store(c, process.argv[6]);
fs.writeSync(2, `${m.lost}|${m.card.wrong.join(';')}|${said}|${no}|${Buffer.from(hello).toString('latin1').length}|${c.cpmFiles(4).map(f => f.name + ' ' + f.length)}`);
fs.writeFileSync(1, Buffer.from(m.out));
'''
ZORK = '''
const fs = require('fs'), { Machine, Card } = require(process.argv[2]);
const m = new Machine(); m.rom.set(fs.readFileSync(process.argv[3]));
load(m.card, process.argv[4]);
for (let i = 0; i < 65536; i++) m.ram[i] = Math.random() * 256;
m.run(900000);
const bursts = fs.readFileSync(0);       // as model.c bursts takes them: two bytes of length, and the keys
for (let at = 0; at < bursts.length; at += 2 + bursts.readUInt16BE(at)) {
  m.send(bursts.subarray(at + 2, at + 2 + bursts.readUInt16BE(at)));
  let sent = m.out.length, quiet = m.steps;
  while (m.steps < quiet + 3e7 + 12800) { m.run(m.steps + 1); if (m.unsent() || m.out.length !== sent) { sent = m.out.length; quiet = m.steps; } }
}
store(m.card, process.argv[5]);
// and the page's buttons, with files of more than 64K: as tools/card.py does it
const c = new Card(); load(c, process.argv[4]);
const said = c.files().map(f => `${f.name} ${f.length} ${c.read(f.name).length}`).join(',');
const no = [c.write('HUGE.Z3', Buffer.alloc(131073, 1))].filter(x => x).length;
c.write('FULL.Z3', Buffer.alloc(131072, 3)); c.write('LONG.Z3', Buffer.alloc(100000, 5)); c.remove('ZORK2.Z3'); c.write('SHORT.BAS', Buffer.from('10 END\\r\\n'));
store(c, process.argv[6]);
fs.writeSync(2, `${m.lost}|${m.card.wrong.join(';')}|${said}|${no}`);
fs.writeFileSync(1, Buffer.from(m.out));
'''


def node(args, **how):
    """Run one of the scripts here on the page's machine. What the ROM sends begins with a clean screen, Escape and c (banks/shared/clean.asm).
    tools/model.c takes that off, so it is taken off here too. (tools/test_clean.js looks whether it comes)"""
    done = subprocess.run(['node', *args], **how)
    if done.stdout:
        done.stdout = done.stdout.replace(*((b'\x1bc', b'') if isinstance(done.stdout, bytes) else ('\x1bc', '')))
    return done


def zork(path, machine):
    """Zork on the page's machine and on the model, and the page's way with files of more than 64K."""
    rom = places.rom('zork.bin')
    stories = [(f'ZORK{n}.Z3'.encode(), open(os.path.join(places.ZORK, f'ZORK{n}.Z3'), 'rb').read()) for n in (1, 2, 3)]
    ready = cardfile.Card()
    ready.format()
    for name, data in stories:
        ready.write(name, data)
    ready.save(path('zork.img'))
    open(path('zork.js'), 'w').write(IMAGES + ZORK)
    # (a line at a time: a key that comes while the story prints would be kept for the next line, in both, but why lean on it)
    # And moves that nothing random shows in: how long each machine waits for a key stirs its random numbers, and
    # the two do not wait the same number of steps
    lines = (b'1', b'open mailbox\r', b'take leaflet\r', b'inventory\r', b'save\r', b'page\r', b'drop leaflet\r', b'look\r', b'restore\r', b'page\r', b'inventory\r')
    keys = b''.join(len(k).to_bytes(2, 'big') + k for k in lines)
    env = dict(os.environ, MODEL_CARD=path('zork.img'), MODEL_CARD_OUT=path('zork-c.img'), MODEL_QUIET='30000000')
    c = subprocess.run([path('model'), 'bursts', rom, '640', '0'], check=True, capture_output=True, env=env, input=keys)
    js = node([path('zork.js'), machine, rom, path('zork.img'), path('zork-js.img'), path('zork-made.img')],
                        check=True, capture_output=True, input=keys)
    lost, wrong, said, no = js.stderr.decode().split('|')
    c_card, js_card = (cardfile.Card.load(path(n)) for n in ('zork-c.img', 'zork-js.img'))
    files = [(name, len(data)) for name, data in stories] + [(b'page.SAV', 512 * (2 + stories[0][1][14] // 2))]
    # (the files, not the images: a saved game holds the whole of the stack's two pages, and the words that the
    # story has not used are whatever RAM happened to hold)
    sav_c, sav_js = c_card.read(b'page.SAV'), js_card.read(b'page.SAV')
    deep = sav_c[255]
    same = (c_card.files() == js_card.files() and all(c_card.read(name) == js_card.read(name) == data for name, data in stories)
            and sav_c[512:] == sav_js[512:] and sav_js[255] == deep and sav_c[:deep] == sav_js[:deep] and sav_c[256:256 + deep] == sav_js[256:256 + deep])
    if (js.stdout != c.stdout or lost != '0' or wrong or b'card:' in c.stderr or not same
            or [f[1:] for f in js_card.files()] != files or js.stdout.count(b'You are carrying:\r\n  A leaflet') != 2 or b'ZORK I: The Great Underground Empire' not in js.stdout):
        sys.exit(f'Zork: the page and the model do not do the same\n{wrong}\n{c.stderr[:200]!r}\n{js.stdout[-300:]!r}\n{c.stdout[-300:]!r}\n{js_card.files()}')
    try:
        ready.write(b'HUGE.Z3', bytes([1]) * 131073)
        sys.exit('tools/card.py took a file of 131,073 bytes')
    except ValueError:
        pass
    ready.write(b'FULL.Z3', bytes([3]) * 131072)
    ready.write(b'LONG.Z3', bytes([5]) * 100000)
    ready.delete(b'ZORK2.Z3')
    ready.write(b'SHORT.BAS', b'10 END\r\n')
    made = cardfile.Card.load(path('zork-made.img'))
    differ = sorted(n for n in set(made.sectors) | set(ready.sectors) if bytes(made.sectors.get(n, bytes(512))) != bytes(ready.sectors.get(n, bytes(512))))
    want = ','.join(f'{name.decode()} {len(data)} {len(data)}' for name, data in stories)
    if differ or said != want or no != '1' or made.files() != [(1, b'SHORT.BAS', 8), (1, b'ZORK1.Z3', len(stories[0][1])), (3, b'ZORK3.Z3', len(stories[2][1])), (4, b'FULL.Z3', 131072), (5, b'LONG.Z3', 100000)]:
        sys.exit(f'Zork\'s files: the page and tools/card.py do not make the same card: {said} {no} {made.files()}, and sectors {differ[:8]} differ')
    print(f'Zork: a story picked from the list, played, saved and restored is the same on the page as in the model: {len(js.stdout):,} characters, '
          f'and the same card. And the page reads and makes files of more than 64K as tools/card.py does')


def cpm(path, machine, clone):
    """CP/M on the page's machine and on the model, and the page's way with CP/M's drives."""
    rom = places.rom('z80.bin')
    ready = build_cpm.card(clone)
    ready.save(path('cpm.img'))
    open(path('cpm.js'), 'w').write(IMAGES + CPM)
    # (a command at a time: a key that comes while CP/M lists a directory stops the list)
    keys = b''.join(len(k).to_bytes(2, 'big') + k for k in (b'DIR\r', b'PIP B:=A:PIP.COM[V]\r', b'DIR B:\r', b'STAT B:\r'))
    env = dict(os.environ, MODEL_CARD=path('cpm.img'), MODEL_CARD_OUT=path('cpm-c.img'), MODEL_QUIET='60000000')
    c = subprocess.run([path('model'), 'bursts', rom, '640', '0'], check=True, capture_output=True, env=env, input=keys)
    js = node([path('cpm.js'), machine, rom, path('cpm.img'), path('cpm-js.img'), path('cpm-made.img')],
                        check=True, capture_output=True, input=keys)
    lost, wrong, said, no, hello, big = js.stderr.decode().split('|')
    c_card, js_card = (cardfile.Card.load(path(n)) for n in ('cpm-c.img', 'cpm-js.img'))
    pip = ready.drive('A').files()['PIP.COM']
    if (js.stdout != c.stdout or lost != '0' or wrong or b'card:' in c.stderr or c_card.sectors != js_card.sectors
            or js_card.drive('B').files() != {'PIP.COM': pip} or b'B: PIP      COM' not in js.stdout):
        sys.exit(f'CP/M: the page and the model do not do the same\n{wrong}\n{c.stderr[:200]!r}\n{js.stdout[-300:]!r}\n{c.stdout[-300:]!r}')
    # the same files on and off with tools/card.py: the two cards must be the same, byte for byte
    hello_text = ready.drive('A').take('HELLO.ASM')
    for name in ('TOOLONGNAME.TXT', 'A.B.C', 'A?.TXT'):
        try:
            ready.drive('B').add(name, pip)
            sys.exit(f'tools/card.py took the name {name}')
        except ValueError:
            pass
    ready.drive('B').add('pip2.com', pip)
    ready.drive('B').add('Hello.asm', hello_text)
    ready.drive('C').add('NOTES.TXT', b'a line\nanother\r\nno end')
    ready.drive('E').add('BIG.BIN', bytes([7]) * 100001)
    ready.drive('E').add('EMPTY.TXT', b'')
    ready.drive('E').add('EXACT.BIN', bytes([9]) * 32768)
    ready.drive('E').add('12:EXACT.BIN', bytes([8]) * 300)
    ready.drive('E').add('3:GONE.BIN', pip)
    ready.drive('E').delete('3:GONE.BIN')
    ready.drive('A').add('B8S.COM', pip)
    ready.drive('A').delete('DDT.COM')
    made = cardfile.Card.load(path('cpm-made.img'))
    free = ready.drive('A').free()[0]                           # (B8S.COM took a block since then, and DDT.COM left one)
    differ = sorted(n for n in set(made.sectors) | set(ready.sectors) if bytes(made.sectors.get(n, bytes(512))) != bytes(ready.sectors.get(n, bytes(512))))
    if (differ or said != f'true,true,{len(build_cpm.files(clone))},{free},512' or no != '3' or hello != str(len(hello_text))
            or big != 'BIG.BIN 100096,EMPTY.TXT 0,EXACT.BIN 32768,12:EXACT.BIN 384' or made.drive('C').take('NOTES.TXT') != b'a line\r\nanother\r\nno end'):
        sys.exit(f"CP/M's drives: the page and tools/card.py do not make the same card: {said} {no} {hello} {big}, and sectors {differ[:8]} differ")
    print(f'CP/M: it starts, lists a drive and copies a file the same on the page as in the model: {len(js.stdout):,} characters, and the same card. '
          f'And the page puts files on CP/M\'s drives and takes them off as tools/card.py does')


def z80(path, machine, clone):
    """The Z80 of ROM bank 9 on the page's machine and on the model: BBC BASIC, and a copy, from the card that has what only it can run."""
    rom = places.rom('z80.bin')
    ready = build_cpm.card(clone, z80=True)
    ready.save(path('z80.img'))
    keys = b''.join(len(k).to_bytes(2, 'big') + k for k in (b'DIR D:\r', b'BBCBASIC\r', b'PRINT SIN(1)\r', b'*BYE\r', b'PIP B:=D:B8SZ.COM[V]\r'))
    env = dict(os.environ, MODEL_CARD=path('z80.img'), MODEL_CARD_OUT=path('z80-c.img'), MODEL_QUIET='60000000')
    c = subprocess.run([path('model'), 'bursts', rom, '640', '0'], check=True, capture_output=True, env=env, input=keys)
    js = node([path('cpm.js'), machine, rom, path('z80.img'), path('z80-js.img'), path('cpm-made.img')], check=True, capture_output=True, input=keys)
    lost, wrong = js.stderr.decode().split('|')[:2]
    c_card, js_card = (cardfile.Card.load(path(n)) for n in ('z80-c.img', 'z80-js.img'))
    if (js.stdout != c.stdout or lost != '0' or wrong or b'card:' in c.stderr or c_card.sectors != js_card.sectors
            or js_card.drive('B').files() != {**ready.drive('B').files(), 'B8SZ.COM': ready.drive('D').files()['B8SZ.COM']} or b'0.841470985' not in js.stdout):
        sys.exit(f'the Z80: the page and the model do not do the same\n{wrong}\n{c.stderr[:200]!r}\n{js.stdout[-300:]!r}\n{c.stdout[-300:]!r}')
    print(f'the Z80: BBC BASIC and a copy are the same on the page as in the model: {len(js.stdout):,} characters, and the same card')


def apple1(path, machine):
    """The Apple 1 and FILES on the page's machine and on the model: the monitor, the card's code, BASIC, and the file manager's list."""
    ready = cardfile.Card()
    ready.format()
    for name in ('BASIC.A1', 'B8SCRIPT.A1'):
        ready.write(name.encode(), open(os.path.join(places.APPLE1, 'files', name), 'rb').read())
    ready.save(path('apple.img'))
    open(path('apple.js'), 'w').write(IMAGES + CPM.split('// and the page\'s buttons')[0] + "fs.writeSync(2, `${m.lost}|${m.card.wrong.join(';')}`);\nfs.writeFileSync(1, Buffer.from(m.out));\n")
    for name, lines, want in (('6502', (b'1', b'FF00.FF0F\r', b'300: A9 C1 20 EF FF 4C 1F FF\r', b'300R\r', b'C100R\r', b'BASIC\r', b'BD61R\r', b'\r', b'\r', b'PRINT SQR(2)\r', b'10 PRINT 7*6\r', b'SAVE "X"\r', b'NEW\r',
                                          b'LOAD "X"\r', b'RUN\r'), (b'1.41421356', b'\r\n 42')),
                              ('files', (b'F A1\r', b'\x1b', b'\x1b[C\x1b', b'D BASIC.A1\r', b'L'), (b'B8SCRIPT.A1',))):
        rom, keys = places.rom(name + '.bin'), b''.join(len(k).to_bytes(2, 'big') + k for k in lines)
        env = dict(os.environ, MODEL_CARD=path('apple.img'), MODEL_CARD_OUT=path('apple-c.img'), MODEL_QUIET='60000000')
        c = subprocess.run([path('model'), 'bursts', rom, '640', '0'], check=True, capture_output=True, env=env, input=keys)
        js = node([path('apple.js'), machine, rom, path('apple.img'), path('apple-js.img')], check=True, capture_output=True, input=keys)
        lost, wrong = js.stderr.decode().split('|')
        c_card, js_card = (cardfile.Card.load(path(n)) for n in ('apple-c.img', 'apple-js.img'))
        # (what $0300 held before is whatever RAM woke up with)
        said = [re.sub(rb'(#\r\n\r\n0300: )..'.replace(b'#', b'1F FF'), rb'\1xx', out.replace(b'\x1bc', b'')) for out in (js.stdout, c.stdout)]
        if (said[0] != said[1] or lost != '0' or wrong or c_card.files() != js_card.files() or any(w not in js.stdout for w in want)
                or any(c_card.read(n) != js_card.read(n) for _, n, _ in c_card.files())):
            sys.exit(f'{name}: the page and the model do not do the same\n{wrong}\n{js.stdout[-600:]!r}\n{c.stdout[-600:]!r}')
        print(f'{name}: {len(js.stdout):,} characters the same on the page as in the model, and the same card')


KIM1 = '''
const fs = require('fs'), { Machine, Panel } = require(process.argv[2]);
const m = new Machine(); m.rom.set(fs.readFileSync(process.argv[3])); load(m.card, process.argv[4]);
let said = 0;
// it does the lines that tools/kim1_bench.c does, and answers as that does
for (const line of fs.readFileSync(0, 'utf8').trim().split('\\n')) {
  const [word, n, more] = line.split(' ');
  let answer = 'ok';
  if (word === 'panel') m.panel.there = n === '1';
  else if (word === 'power') m.powerUp();
  else if (word === 'reset') m.reset();
  else if (word === 'run') { for (const end = m.steps + Math.round(n * 7.3728); m.steps < end;) m.run(Math.min(end, m.steps + 1000)); }
  else if (word === 'down') m.panel.keys |= 1 << n;
  else if (word === 'up') m.panel.keys = 0;
  else if (word === 'poke') Buffer.from(more, 'hex').forEach((b, i) => { m.ram[parseInt(n, 16) + i] = b; });
  else if (word === 'type') m.send(Buffer.from(n, 'hex'));
  else if (word === 'digits') answer = Buffer.from(m.panel.digits()).toString('hex').toUpperCase();
  else if (word === 'said') { answer = Buffer.from(m.out.slice(said)).toString('hex').toUpperCase().replace('1B63', ''); said = m.out.length; }
  console.log(answer);
}
// The chip's faults, one after the other: [steps since the last store, what is stored], and what it has to say of them
const order = (b, low = 3, high = 3) => [0, 1, 2, 3, 4, 5, 6, 7].flatMap(i => [[high, b >> i & 1], [low, 2 | b >> i & 1]]);
const start = [[8, 3]], keys = [...start, ...order(0x42)];
const faults = [[[...start, ...order(0x40), [8, 7], [8, 3], ...order(0xC0), ...order(0x55), [8, 7], [8, 3], ...order(0x8F), [8, 7]], ''],
  [[...start, ...order(0x40, 2)], 'the clock low'], [[...start, ...order(0x40, 3, 2)], 'the clock high'],
  [[...start, [3, 0], [3, 3]], 'the data changed'], [[...start, ...order(0x40), [7, 7]], 'the select going high'],
  [[...start, [3, 1], [3, 3], [8, 7]], 'middle of a byte'], [[...start, ...order(0x40), [8, 7], [7, 3]], 'the select high'], [[[8, 5], [8, 1]], 'not high and still'],
  [[...start, ...order(0x05)], 'no order'], [[...keys, [14, 1]], 'to the first key'], [[...keys, [15, 1], [2, 'read']], 'to the look at the data'],
  [[...keys, [15, 1], ...Array(32).fill([[3, 3], [3, 1]]).flat()], 'more than four bytes'], [[...keys, [15, 1], [3, 'read']], '']];
const missed = faults.filter(([does, want]) => {
  const p = new Panel(); let steps = 100;
  for (const [after, v] of does) { steps += after; if (v === 'read') p.read(steps); else p.wires(v, steps); }
  return want ? !p.wrong.length || !p.wrong[0].includes(want) : p.wrong.length;
}).map(([, want]) => want || 'nothing wrong');
fs.writeSync(2, `${m.lost}|${[...m.card.wrong, ...m.panel.wrong].join(';')}|${missed}`);
'''


def kim1(path, machine):
    """The KIM-1 of ROM bank 11 on the page's machine and on the model, with the panel and with the terminal alone."""
    kim1_.setup()
    open(path('kim1.js'), 'w').write(IMAGES + KIM1)
    build_kim1.new_card().save(path('kim1.img'))
    #       a program that counts in the last two digits: INC INH, JSR SCANDS, JMP to itself. One step of it, then off it goes, and ST
    keys = ['AD', *'0200', 'DA', *'E6', '+', *'F9', '+', *'20', '+', *'1F', '+', *'1F', '+', *'4C', '+', *'00', '+', *'02', 'AD', *'0200', 'SST', 'GO', 'SST', 'GO', 'ST',
            'AD', *'17F9', 'DA', *'01', 'AD', *'1873', 'GO', 2000, 'AD', *'0200', 'GO', '5', 'F', 'A']
    for panel in (True, False):
        # (RAM wakes up with junk that is not the same in both, and the digits would show it: so it is made 0, and then comes a reset)
        lines = [f'panel {int(panel)}', 'power', 'poke 0 ' + '00' * 0x10000, 'reset', 'run 400000', 'type 32', 'run 400000', 'said']        # (2, at the menu, is the KIM-1)
        for key in keys:
            if isinstance(key, int): lines.append(f'run {key * 1000}')
            elif panel: lines += [f'down {kim1_.KEYS[key]}', 'run 60000', 'up', 'run 60000', 'digits']
            else: lines += ['type ' + kim1_.TYPED[key].encode().hex(), 'run 270000', 'said', 'run 7000', 'said', 'run 7000', 'said']
            #       (three looks: a game changes its digits all the time, and one may be caught half drawn)
        text = '\n'.join(lines) + '\n'
        c = subprocess.run([os.path.join(kim1_.B, 'kim1_bench'), kim1_.ROM], check=True, capture_output=True, text=True, input=text, env=dict(os.environ, MODEL_CARD=path('kim1.img'), MODEL_CARD_OUT=path('kim1-c.img')))
        js = node([path('kim1.js'), machine, kim1_.ROM, path('kim1.img')], check=True, capture_output=True, text=True, input=text)
        lost, wrong, missed = js.stderr.split('|')
        ours, theirs = js.stdout.split('\n'), [re.sub(r' \d+$', '', line) for line in c.stdout.split('\n')]     # (the bench also counts the lights' bytes)
        if lost != '0' or wrong or missed or c.stderr:
            sys.exit(f"the KIM-1: {lost} characters lost, {wrong or 'nothing'} wrong, and the page's chip did not find: {missed}. {c.stderr[:300]}")
        if not panel:                                       # what is on the screen is held together, not in which order it was drawn.
            # And a character comes a few steps sooner in the one than in the other: so while the count runs, and where ST
            # catches it, they need not agree. From the second GO to the address 17F9 they are not held together
            second = keys.index('GO', keys.index('GO') + 1)
            typed = [i + 2 for i, line in enumerate(lines) if line.startswith('type ')]         # the first look after each key
            loose = {i + look for i in typed[second:second + 6] for look in (0, 2, 4)}
            for sent in ours, theirs:
                screen = kim1_.Screen()
                for i, line in enumerate(sent):
                    if line != 'ok':
                        screen.put(bytes.fromhex(line).decode('latin-1'))
                        sent[i] = screen.text()
            for i in typed:                                 # it is enough if they agree in one of the three
                if any(ours[i + look] == theirs[i + look] for look in (0, 2, 4)): loose |= {i, i + 2, i + 4}
        for n, (a, b) in enumerate(zip(ours, theirs, strict=True)):
            if a != b and (panel or n not in loose):
                sys.exit(f'the KIM-1, panel {panel}: after "{lines[n - 2][:40]}", line {n}, the page shows {a} and the model {b}')
        print(f"the KIM-1, {'with the panel' if panel else 'on the terminal alone'}: keyed in, stepped, run, stopped, and Lunar Lander off the card: {len(keys)} keys, and the same after each")


PASCAL = CPM.split('// and the page')[0].replace('6e7', '2e7').replace('m.run(m.steps + 1)', 'm.run(m.steps + 500)') + '''
// and the page's buttons: files on to the p-System's volumes and off them, as tools/psystem.py does it
const { inflate } = require(process.argv[2]), zlib = require('zlib');
const c = new Card(); load(c, process.argv[4]);
const text = Buffer.from(process.argv[7], 'base64'), big = Buffer.alloc(300 * 512 + 7, 7);
const no = [c.volAdd(9, 'A:B', text), c.volAdd(9, 'A.NAME.TOO.LONG.FOR.IT', text), c.volAdd(11, 'BIG.DATA', big), c.volAdd(9, 'L.PAS', Buffer.alloc(1100, 65))].filter(x => x).length;
for (const [name, data] of [['one.pas', text], ['Two.txt', Buffer.from('')], ['THREE.CODE', big], ['four.text', Buffer.from('no end')], ['FIVE', Buffer.alloc(512, 5)]]) c.volAdd(9, name, data);
c.volRemove(9, 'TWO.TEXT'); c.volAdd(9, 'SIX', Buffer.alloc(1)); c.volAdd(9, 'ONE.TEXT', Buffer.from('shorter now\\n'));
c.volAdd(9, 'SEVEN.PAS', text); c.volFormat(12, 'DISK12');
const packed = zlib.deflateRawSync(big), whole = inflate(packed);
store(c, process.argv[6]);
fs.writeSync(2, `${m.lost}|${m.card.wrong.join(';')}|${no}|${Buffer.from(c.volTake(9, 'SEVEN.TEXT')).toString('base64')}|${c.vol(9).free}|${big.equals(Buffer.from(whole))}|${c.volThere(10)}`);
fs.writeFileSync(1, Buffer.from(m.out));
'''


def pascal(path, machine):
    """The p-System on the page's machine and on the model, and the page's way with its volumes."""
    rom = places.rom('pascal.bin')
    ready = cardfile.Card()
    v = {unit: build_simulator.psystem.Volume(ready, unit) for unit in (4, 9, 11, 12)}
    v[4].load(open(os.path.join(places.PSYSTEM, 'mended.vol'), 'rb').read())
    v[9].format('WORK', 400)
    v[11].format('SMALL', 20)
    ready.save(path('pascal.img'))
    open(path('pascal.js'), 'w').write(IMAGES + PASCAL)
    keys = b''.join(len(k).to_bytes(2, 'big') + k for k in (b'E', b'\r', b'I', b'PROGRAM P; BEGIN WRITELN(6*7) END.\r', b'\x03', b'Q', b'U', b'R'))
    env = dict(os.environ, MODEL_CARD=path('pascal.img'), MODEL_CARD_OUT=path('pascal-c.img'), MODEL_QUIET='20000000')
    text = b'PROGRAM X;\r\n  BEGIN\n\tEND.\n' + b''.join(b'%*d\n' % (i % 90 + 1, i) for i in range(300)) + b'\nlast'
    c = subprocess.run([path('model'), 'bursts', rom, '640', '0'], check=True, capture_output=True, env=env, input=keys)
    js = node([path('pascal.js'), machine, rom, path('pascal.img'), path('pascal-js.img'), path('pascal-made.img'), base64.b64encode(text).decode()],
                        check=True, capture_output=True, input=keys)
    lost, wrong, no, back, free, whole, there = js.stderr.decode().split('|')
    c_card, js_card = (cardfile.Card.load(path(n)) for n in ('pascal-c.img', 'pascal-js.img'))
    if js.stdout != c.stdout or lost != '0' or wrong or b'card:' in c.stderr or c_card.sectors != js_card.sectors or b'Running...' not in js.stdout or b'\r\n42' not in js.stdout:
        sys.exit(f'The p-System: the page and the model do not do the same\n{wrong}\n{c.stderr[:200]!r}\n{js.stdout[-500:]!r}\n{c.stdout[-500:]!r}')
    big, refused = bytes([7]) * (300 * 512 + 7), 0
    for unit, name, data in ((9, 'A:B', text), (9, 'A.NAME.TOO.LONG.FOR.IT', text), (11, 'BIG.DATA', big), (9, 'L.PAS', b'A' * 1100)):
        try:
            v[unit].add(name, data)
        except ValueError:
            refused += 1
    for name, data in (('one.pas', text), ('Two.txt', b''), ('THREE.CODE', big), ('four.text', b'no end'), ('FIVE', bytes([5]) * 512)):
        v[9].add(name, data)
    v[9].delete('TWO.TEXT')
    v[9].add('SIX', b'\0')
    v[9].add('ONE.TEXT', b'shorter now\n')
    v[9].add('SEVEN.PAS', text)
    v[12].format('DISK12')
    made = cardfile.Card.load(path('pascal-made.img'))
    differ = sorted(n for n in set(made.sectors) | set(ready.sectors) if bytes(made.sectors.get(n, bytes(512))) != bytes(ready.sectors.get(n, bytes(512))))
    used = sum(f[2] - f[1] for f in v[9].files())
    if differ or no != '4' or refused != 4 or base64.b64decode(back) != v[9].take('SEVEN.TEXT') or free != str(400 - 6 - used) or whole != 'true' or there != 'false':
        sys.exit(f"The p-System's volumes: the page and tools/psystem.py do not make the same card: {no} {refused} {free} {whole} {there}, and sectors {differ[:8]} differ")
    print(f'The p-System: a program typed in its editor, compiled and run is the same on the page as in the model: {len(js.stdout):,} characters, and the same card. '
          f'And the page puts files on its volumes and takes them off as tools/card.py does')


FLEX_JS = CPM.split("store(m.card, process.argv[5]")[0].replace('6e7', '3e7').replace(
    "{ Machine, Card, CPM_FIRST }", "{ Machine, Card, FlexDisk, FLEX_FIRST, FLEX_SECTORS }") + '''
fs.writeFileSync(process.argv[5], m.card.image(FLEX_FIRST, 2 * FLEX_SECTORS));
// and the page's buttons: FLEX's disks, as tools/flexdisk.py makes them
const day = [12, 29, 26], out = {};
const w = FlexDisk.fresh(80, 72, 'WORK', day);
out.fresh = Buffer.from(w.d).toString('base64');
const text = Buffer.from('HELLO\\r\\nA SECOND LINE\\nNO END'), big = Buffer.alloc(100001, 7);
out.no = [w.add('A.B.C', text, day), w.add('1BAD.TXT', text, day), w.add('TOOLONGNAME.TXT', text, day),
          w.add('HUGE.BIN', Buffer.alloc(80 * 72 * 256), day)].filter(x => x).length;
w.add('hello.txt', text, day); w.add('BIG.BIN', big, day); w.add('NOTES.TXT', Buffer.from('one\\n'), day);
w.remove('HELLO.TXT'); w.add('NOTES.TXT', Buffer.from('two lines\\nnow\\n'), day);
w.add('PACKED.TXT', Buffer.from([65, 9, 5, 66, 13, 0, 0]), day);
out.kept = w.add('NOTES.TXT', Buffer.alloc(80 * 72 * 256), day) !== '' && !!w.find('NOTES.TXT');
const c = new Card(); c.flexPut(1, w.d);
const back = c.flexDisk(1);
out.disk = Buffer.from(back.d).toString('base64');
out.files = back.files().map(f => f.name + ' ' + f.length).join(',');
out.notes = Buffer.from(back.takeOff('NOTES.TXT')).toString('latin1');
out.packed = Buffer.from(back.takeOff('PACKED.TXT')).toString('latin1');
out.big = Buffer.from(back.read('BIG.BIN')).subarray(0, 100001).equals(big);
const short = new FlexDisk(fs.readFileSync(process.argv[6]));
out.track0 = short.track0; out.plain = Buffer.from(short.plain()).toString('base64');
fs.writeSync(2, JSON.stringify(Object.assign(out, { lost: m.lost, wrong: m.card.wrong.join(';') })));
fs.writeFileSync(1, Buffer.from(m.out));
'''


def flex(path, machine, clone):
    """FLEX on the page's machine and on the model, with a B8Script program run, and the page's way with FLEX's disks."""
    rom, day = places.rom('6809.bin'), build_simulator.DAY
    disks = (build_flex.system_disk(clone, date=day, own=False), flexdisk.new(80, 72, 'WORK', date=day))
    disks[1].write('HI.B8S', b'"HELLO FROM B8SCRIPT/;"$', date=day)
    with open(path('flex.img'), 'wb') as f:                     # (a sparse file: nothing before drive 0)
        for d, disk in enumerate(disks):
            f.seek((flexdisk.CARD_FIRST + d * flexdisk.CARD_DRIVE) * 512)
            f.write(bytes(disk.d))
    short = flexdisk.new(40, 18, 'SHORT', date=day)              # a disk whose track 0 has 10 sectors, not 18
    open(path('short.dsk'), 'wb').write(bytes(short.d[:10 * 256]) + bytes(short.d[18 * 256:]))
    open(path('flex.js'), 'w').write(IMAGES + FLEX_JS)
    keys = b''.join(len(k).to_bytes(2, 'big') + k for k in (b'', b'12,29,26\r', b'CAT\r', b'\x1b', b'\x1b', b'\x1b', b'COPY 0.CAT.CMD 1.CAT.CMD\r', b'CAT 1\r', b'B8S 1.HI\r'))
    env = dict(os.environ, MODEL_CARD=path('flex.img'), MODEL_CARD_OUT=path('flex-c.img'), MODEL_QUIET='30000000')
    c = subprocess.run([path('model'), 'bursts', rom, '640', '0'], check=True, capture_output=True, env=env, input=keys)
    js = node([path('flex.js'), machine, rom, path('flex.img'), path('flex-js.img'), path('short.dsk')],
                        check=True, capture_output=True, input=keys)
    out = json.loads(js.stderr)
    with open(path('flex-c.img'), 'rb') as f:
        f.seek(flexdisk.CARD_FIRST * 512)
        c_flex = f.read()
    if (js.stdout != c.stdout or out['lost'] or out['wrong'] or b'card:' in c.stderr or c_flex != open(path('flex-js.img'), 'rb').read()
            or b'+++' not in js.stdout or b'CAT     .CMD' not in js.stdout.split(b'CAT 1')[-1]
            or b'B8S 1.HI\r\r\nHELLO FROM B8SCRIPT\r\n' not in js.stdout or not js.stdout.rstrip(b'\0').endswith(b'+++')):
        sys.exit(f'FLEX: the page and the model do not do the same\n{out["wrong"]}\n{c.stderr[:200]!r}\n{js.stdout[-500:]!r}\n{c.stdout[-500:]!r}')
    # the same disk made with tools/flexdisk.py: the two must be the same, byte for byte
    work, text, refused = flexdisk.new(80, 72, 'WORK', date=day), 'HELLO\r\nA SECOND LINE\nNO END', 0
    fresh = bytes(work.d)
    for name, data in (('A.B.C', b'x'), ('1BAD.TXT', b'x'), ('TOOLONGNAME.TXT', b'x'), ('HUGE.BIN', bytes(80 * 72 * 256))):
        try:
            work.write(name, data, date=day)
        except flexdisk.NotFlex:
            refused += 1
    work.write('HELLO.TXT', flexdisk.to_flex_text(text), date=day)
    work.write('BIG.BIN', bytes([7]) * 100001, date=day)
    work.write('NOTES.TXT', b'one\r', date=day)
    work.delete('HELLO.TXT')
    work.write('NOTES.TXT', b'two lines\rnow\r', date=day)
    work.write('PACKED.TXT', bytes([65, 9, 5, 66, 13, 0, 0]), date=day)
    try:
        work.write('NOTES.TXT', bytes(80 * 72 * 256), date=day)
    except flexdisk.NotFlex:
        refused += 1
    files = ','.join(f'{f["name"]} {f["sectors"] * flexdisk.DATA}' for f in work.files())
    plain = flexdisk.plain(flexdisk.Disk(open(path('short.dsk'), 'rb').read()))
    if (base64.b64decode(out['fresh']) != fresh or base64.b64decode(out['disk']) != bytes(work.d) or refused != 5 or out['no'] != 4
            or out['kept'] is not True or out['files'] != files or out['big'] is not True or out['notes'] != work.read_text('NOTES.TXT')
            or out['packed'] != work.read_text('PACKED.TXT') or out['track0'] != 10 or base64.b64decode(out['plain']) != plain):
        sys.exit(f"FLEX's disks: the page and tools/flexdisk.py do not make the same disks: {out['no']} {refused} {out['kept']} "
                 f"{out['files']} / {files}, {out['notes']!r} {out['packed']!r} {out['track0']}")
    print(f'FLEX: it starts, lists drive 0, copies a command to drive 1 and runs a B8Script program the same on the page as in the model: {len(js.stdout):,} '
          f'characters, and the same card. And the page makes FLEX\'s disks, and puts files on them and takes them off, as tools/flexdisk.py does')



PDP11_JS = CPM.split("store(m.card, process.argv[5]")[0].replace("{ Machine, Card, CPM_FIRST }", "{ Machine, RK_FIRST, RK_SECTORS }").replace(
    '6e7', '4e7') + '''
fs.writeFileSync(process.argv[5], m.card.image(RK_FIRST, m.card.rkAt(4) - RK_FIRST));
fs.writeSync(2, JSON.stringify({ lost: m.lost, wrong: m.card.wrong.join(';'), sectors: RK_SECTORS }));
fs.writeFileSync(1, Buffer.from(m.out));
'''


PDP8_KEYS = r'''
const fs = require('fs'), { Machine } = require(process.argv[2]);
const wrong = what => { console.error(what); process.exit(1); };
const begin = () => {                        // a machine at OS/8's dot
  const m = new Machine(); m.rom.set(fs.readFileSync(process.argv[3])); load(m.card, process.argv[4]);
  m.go = seconds => m.run(m.steps + Math.round(seconds * 7372800));
  m.ask = (keys, seconds = 2) => { m.type(Buffer.from(keys)); m.go(seconds); };
  m.text = () => Buffer.from(m.out).toString('latin1');
  m.go(2); return m;
};
for (const [command, seconds] of [['TYPE UF.PA\r', 1], ['DIR SYS:\r', 0.6], ['PAL UF\r', 3], ['EXE HELLO.FT\r', 4]]) {
  const m = begin(); m.ask(command, seconds); m.send([88]); m.go(0.3); m.send([3]); m.go(1);
  if (!/\r\n\.$/.test(m.text())) wrong(`${command}: a key that nobody wants, then Ctrl-C, and no dot`);
}
let m = begin(); m.ask('TYPE UF.PA\r', 1); m.send([19]); m.go(0.3);
const held = m.out.length; m.go(1); if (m.out.length !== held) wrong('Ctrl-S does not hold');
m.send([17]); m.go(1); if (m.out.length < held + 500) wrong('Ctrl-Q does not go on');
const lines = Array.from({ length: 40 }, (_, i) => `${i * 10 + 10} PRINT "LINE NUMBER ${i + 1} OF THEM"`);
m = begin(); m.ask('R BASIC\r'); m.ask('NEW\r'); m.ask('P.BA\r'); m.send(Buffer.from(lines.join('\r') + '\r')); m.go(10);
const from = m.out.length; m.ask('LIST\r', 5);
const lost = lines.filter(line => !m.text().slice(from).includes(line)); if (lost.length) wrong('pasted into BASIC, and lost: ' + lost);
'''


def pdp8(path, machine):
    """The PDP-8 on the page's machine and on the model."""
    open(path('pdp8.js'), 'w').write(IMAGES + PDP11_JS.replace('RK_', 'OS8_').replace('rkAt(4)', 'os8At(2)'))
    disk = os8.load(os.path.join(places.PDP8, 'os8.rk05.gz'))
    with open(path('os8.img'), 'wb') as f:
        f.seek(os8.FIRST * 512)
        f.write(disk)
    keys = b''.join(len(k).to_bytes(2, 'big') + k for k in (b'', b'dix\b\br hello.*\r', b'EXE HELLO.PA\r', b'', b'COPY MINE.BA<HELLO.BA\r', b'TYPE MINE.BA\r', b'DIR\r'))
    env = dict(os.environ, MODEL_CARD=path('os8.img'), MODEL_CARD_OUT=path('os8-c.img'), MODEL_QUIET='40000000')
    c = subprocess.run([path('model'), 'bursts', places.rom('pdp8.bin'), '640', '0'], check=True, capture_output=True, env=env, input=keys)
    js = node([path('pdp8.js'), machine, places.rom('pdp8.bin'), path('os8.img'), path('os8-js.img')], check=True, capture_output=True, input=keys)
    out = json.loads(js.stderr)
    with open(path('os8-c.img'), 'rb') as f:
        f.seek(os8.FIRST * 512)
        c_disk = f.read().rstrip(b'\0')
    if (js.stdout != c.stdout or out['lost'] or out['wrong'] or b'card:' in c.stderr or c_disk != open(path('os8-js.img'), 'rb').read().rstrip(b'\0')
            or out['sectors'] != os8.SECTORS or b'HELLO FROM PAL8' not in js.stdout or b'MINE  .BA   1' not in js.stdout or b'PRINT "HELLO' not in js.stdout):
        sys.exit(f'The PDP-8: the page and the model do not do the same\n{out}\n{c.stderr[:200]!r}\n{js.stdout[-900:]!r}\n{c.stdout[-900:]!r}')
    open(path('keys8.js'), 'w').write(IMAGES + PDP8_KEYS)
    keys = node([path('keys8.js'), machine, places.rom('pdp8.bin'), path('os8.img')], capture_output=True, text=True)
    if keys.returncode:
        sys.exit('The PDP-8: ' + keys.stderr)
    print(f'The PDP-8, OS/8: the same on the page as in the model: {len(js.stdout):,} characters, and the same card')


def pdp11(path, machine):
    """The PDP-11 on the page's machine and on the model: our own test of its devices, and MINI-UNIX if it is there."""
    rom = places.rom('pdp11.bin')
    open(path('pdp11.js'), 'w').write(IMAGES + PDP11_JS)
    unix = os.path.join(test_pdp11.EXT, 'tape1.bin')
    jobs = [('devices.s', [test_pdp11.program('devices.s')] + [b''] * 3, (b'', b'k', b'x', b'y'), b'end\r\n')]
    if os.path.exists(unix):                                        # (it is silent for a while as it starts: hence the two empty ones)
        jobs.append(('MINI-UNIX', [open(unix, 'rb').read()], (b'', b'rkmx\r', b'', b'', b'root\r', b'ls / >x\r', b'sync\r'), b'# '))
    for name, disks, keys, end in jobs:
        with open(path('rk.img'), 'wb') as f:                       # (a sparse file: nothing before drive 0)
            for d, disk in enumerate(disks):
                f.seek((rk05.FIRST + d * rk05.APART) * 512)
                f.write(disk + bytes(-len(disk) % 512))
        keys = b''.join(len(k).to_bytes(2, 'big') + k for k in keys)
        env = dict(os.environ, MODEL_CARD=path('rk.img'), MODEL_CARD_OUT=path('rk-c.img'), MODEL_QUIET='40000000')
        c = subprocess.run([path('model'), 'bursts', rom, '640', '0'], check=True, capture_output=True, env=env, input=keys)
        js = node([path('pdp11.js'), machine, rom, path('rk.img'), path('rk-js.img')], check=True, capture_output=True, input=keys)
        out = json.loads(js.stderr)
        with open(path('rk-c.img'), 'rb') as f:
            f.seek(rk05.FIRST * 512)
            c_disks = f.read().rstrip(b'\0')                       # (each image ends where it likes: after that all is 0)
        js_disks = open(path('rk-js.img'), 'rb').read().rstrip(b'\0')
        if (js.stdout != c.stdout or out['lost'] or out['wrong'] or b'card:' in c.stderr or c_disks != js_disks or out['sectors'] != rk05.SECTORS
                or end not in js.stdout or c_disks[:len(disks[0])] == disks[0] and name != 'devices.s'):
            sys.exit(f'The PDP-11, {name}: the page and the model do not do the same\n{out}\n{c.stderr[:200]!r}\n{js.stdout[-500:]!r}\n{c.stdout[-500:]!r}')
        print(f'The PDP-11, {name}: the same on the page as in the model: {len(js.stdout):,} characters, and the same card')
    if len(jobs) == 1:
        print('The PDP-11: MINI-UNIX is not in ' + os.path.relpath(test_pdp11.EXT, ROOT) + ', and was left out')


CPM65 = '''
const fs = require('fs'), { Machine, Card } = require(process.argv[2]);
const m = new Machine(); m.rom.set(fs.readFileSync(process.argv[3]));
load(m.card, process.argv[4]);
m.run(4e6);
for (const keys of ['4', 'COPY LS.COM X.COM\\r', 'LS X.COM\\r', 'ERA X.COM\\r']) {
  m.send(Buffer.from(keys));
  let sent = m.out.length, quiet = m.steps;
  while (m.steps < quiet + 6e7) { m.run(m.steps + 1); if (m.unsent() || m.out.length !== sent) { sent = m.out.length; quiet = m.steps; } }
}
store(m.card, process.argv[5]);
const c = new Card(); load(c, process.argv[4]);
const said = [];
for (const [what, name, data] of JSON.parse(fs.readFileSync(process.argv[7]))) said.push(what === 'add' ? !c.cpmAdd(-1, name, Buffer.from(data, 'base64')) : !!c.cpmRemove(-1, name) || true);
store(c, process.argv[6]);
fs.writeSync(2, JSON.stringify([m.card.wrong, said, c.cpmFree(-1).blocks, c.cpmFiles(-1).map(f => [f.name, f.length, Buffer.from(c.cpmTake(-1, f.name)).toString('base64')])]));
fs.writeFileSync(1, Buffer.from(m.out));
'''


def cpm65s(path, machine):
    """CP/M-65 on the page's machine, and then the page's way with its drive against tools/card.py's: 120 times a file on to it or off it"""
    import cpm65
    ready, rng = cardfile.Card(), random.Random(65)
    ready.format()
    cpm65.put(ready)
    ready.save(path('c65.img'))
    drive, orders, want, names = cpm65.drive(ready), [], [], [f'F{n}.BIN' for n in range(12)]
    first = drive.files()
    for _ in range(120):
        name, data = rng.choice(names), rng.randbytes(rng.choice((0, 1, 128, 2048, 2049, 16384, 16385, 40000, 120000)))
        if rng.random() < 0.3 and name in drive.files():
            drive.delete(name)
            orders.append(('del', name, ''))
        else:
            drive.add(name, data)
            orders.append(('add', name, base64.b64encode(data).decode()))
        want.append(True)
    for name, data in ('Z80.COM', bytes.fromhex('C30001C9C9C9C9C9')), ('TOOLONGNAME.TXT', b'x'):        # and what must not go on
        orders.append(('add', name, base64.b64encode(data).decode()))
        want.append(False)
    json.dump(orders, open(path('c65.json'), 'w'))
    open(path('c65.js'), 'w').write(IMAGES + CPM65)
    js = node([path('c65.js'), machine, places.rom('6502.bin'), path('c65.img'), path('c65-ran.img'), path('c65-made.img'), path('c65.json')], check=True, capture_output=True)
    wrong, said, free, listed = json.loads(js.stderr)
    ran, made = cpm65.drive(cardfile.Card.load(path('c65-ran.img'))).files(), cardfile.Card.load(path('c65-made.img'))
    if wrong or b'X       COM' not in js.stdout or ran != first:
        sys.exit(f'CP/M-65 on the page: {wrong} {js.stdout[-300:]!r}')
    differ = sorted(n for n in set(made.sectors) | set(ready.sectors) if bytes(made.sectors.get(n, bytes(512))) != bytes(ready.sectors.get(n, bytes(512))))
    if said != want or free != drive.free()[0] or differ or {n: base64.b64decode(d) for n, _, d in listed} != {n: bytes(drive.take(n)) for n in drive.files()}:
        sys.exit(f"CP/M-65's drive: the page and tools/card.py do not make the same: {said} {free} {drive.free()}, and sectors {differ[:8]} differ")
    print(f"CP/M-65: a copy is made, listed and erased on the page, and after {len(want)} files on its drive and off it the page's card is tools/card.py's")


def main():
    clone = os.path.abspath(sys.argv[sys.argv.index('--clone') + 1] if '--clone' in sys.argv else os.path.join(ROOT, '..', 'B8Script'))
    machine = os.path.join(ROOT, 'simulator', 'machine.js')
    there = build_simulator.banks()                             # (a ROM that is in no ROM bank yet has nothing to be held against)
    with tempfile.TemporaryDirectory() as tmp:
        path = lambda name: os.path.join(tmp, name)
        steps_.write_header()                   # (the model takes the table from there)
        subprocess.run(['cc', '-O2', '-o', path('model'), os.path.join(HERE, 'model.c')], check=True)
        if 'pascal' in sys.argv:
            return pascal(path, machine)
        if 'flex' in sys.argv:
            return flex(path, machine, clone)
        if 'kim1' in sys.argv:
            return kim1(path, machine)
        if 'pdp11' in sys.argv:
            return pdp11(path, machine)
        if 'pdp8' in sys.argv:
            return pdp8(path, machine)
        if 'apple1' in sys.argv:
            return apple1(path, machine)
        if 'zork' in sys.argv:
            return zork(path, machine)
        if 'cpm65' in sys.argv:
            return cpm65s(path, machine)
        open(path('trace.js'), 'w').write(IMAGES + TRACE)
        open(path('talk.js'), 'w').write(IMAGES + TALK)
        rng = random.Random(1)
        checked, used, fetch = 0, [i for i, c in enumerate(steps_.by_code()) if c], str(steps_.table()['FETCH'].number)
        for n in range(20):
            open(path('rom'), 'wb').write(bytes(rng.choice(used) for _ in range(16384)))      # (only codes that instructions have)
            open(path('ram'), 'wb').write(rng.randbytes(65536))
            args = [path('rom'), path('ram'), str(STEPS), 'some keys to read'] + [str(rng.randrange(k)) for k in (65536, 256, 2)]
            c = subprocess.run([path('model'), 'trace'] + args, check=True, capture_output=True, text=True).stdout.split('\n')
            js = node([path('trace.js'), machine] + args, check=True, capture_output=True, text=True).stdout.split('\n')
            ends = 0
            for line in js[:-1]:
                steps, pc, mar, a, cy = map(int, line.split())
                if steps > STEPS:
                    break
                got = c[steps - 1].split()
                want = [f'{pc:03X}', f'{mar:04X}', f'{a:02X}', str(cy), fetch]
                if got != want:
                    sys.exit(f'random ROM {n}, step {steps}: the model has {got}, the page {want}')
                ends += 1
            if ends != sum(x.endswith(' ' + fetch) for x in c):
                sys.exit(f'random ROM {n}: the instructions do not take the same steps')
            checked += ends
        print(f'random ROMs: {checked:,} instructions the same')
        if 'random' in sys.argv:
            return

        rom = places.rom('b8script.bin')
        program = ''.join(f'"line {i}"$\r\n' for i in range(300)) + '1 2+#\r\n'
        keys = b'\x12' + program.encode() + b'\x1a\x07\x17'
        c = subprocess.run([path('model'), 'bursts', rom, '640', '0'], check=True, capture_output=True,
                           input=len(keys).to_bytes(2, 'big') + keys)
        js = node([path('talk.js'), machine, rom], check=True, capture_output=True, input=keys)
        lost, speed = js.stderr.split()
        start = c.stdout.find(b'>') + 1                         # model.c has what was sent at power-on too
        if js.stdout.strip() not in c.stdout or program.encode() not in js.stdout or lost != b'0':
            sys.exit('the real ROM: the page and the model do not say the same\n' + repr(js.stdout[:300]) + '\n' + repr(c.stdout[:300]))
        print(f'the real ROM: {len(js.stdout):,} characters the same, none lost. '
              f'This computer could run it {int(speed)} times as fast as the board')

        open(path('card.js'), 'w').write(IMAGES + CARD)
        blank = cardfile.Card()
        blank.format()
        blank.write(b'OLD.B8S', b'1 2+#\r\n')
        blank.save(path('blank.img'))
        made = cardfile.Card()
        made.format()
        made.write(b'A.B8S', b'"a"$\r\n')
        made.write(b'B.TXT', b'x' * 700)
        made.save(path('made.img'))
        for name, keys in (('b8script', b'\x12' + program.encode() + b'\x1aLINES\x13\x04\x0eLINES\x0f\x17'),
                           ('basic', b''.join(b'%d PRINT "line %d"\r' % (i, i) for i in range(1, 150)) + b'SAVE "LINES"\rFILES\rNEW\rLOAD "LINES"\rLIST\r'),
                           ('lisp', b''.join(b"(define (f%d x) (list 'line %d x))\r" % (i, i) for i in range(1, 60)) + b'(save "LINES")\r(files)\r(load "LINES")\r(f7 (f59 1))\r(pp f33)\r')):
            if name not in there:
                print(f'the card: {name} is in no ROM bank yet, and was left out')
                continue
            rom = places.rom(name + '.bin')
            env = dict(os.environ, MODEL_CARD=path('blank.img'), MODEL_CARD_OUT=path('c.img'), MODEL_QUIET='60000000')
            c = subprocess.run([path('model'), 'bursts', rom, '640', '0'], check=True, capture_output=True, env=env,
                               input=len(keys).to_bytes(2, 'big') + keys)
            js = node([path('card.js'), machine, rom, path('blank.img'), path('js.img'), path('made.img'), path('made2.img')],
                                check=True, capture_output=True, input=keys)
            lost, wrong, said, no = js.stderr.decode().split('|')
            # (the files, not the images: after a file's last byte its last sector holds what RAM happened to)
            c_card, js_card = cardfile.Card.load(path('c.img')), cardfile.Card.load(path('js.img'))
            same = c_card.files() == js_card.files() and all(c_card.read(n) == js_card.read(n) for _, n, _ in c_card.files())
            if js.stdout.strip() not in c.stdout or lost != '0' or wrong or b'card:' in c.stderr or not same or len(js_card.files()) != 2:
                sys.exit(f'the card, {name}: the page and the model do not do the same\n{wrong}\n{c.stderr[:200]!r}\n{js.stdout[-200:]!r}\n{c.stdout[-200:]!r}')
        after = cardfile.Card.load(path('made2.img'))
        if said != 'A.B8S 6 6,B.TXT 700 700' or no != '2' or [(n, len(after.read(n))) for _, n, _ in after.files()] != [(b'A.B8S', 1024), (b'NEW.BAS', 8)]:
            sys.exit(f'the card: the page and tools/card.py do not read each other\'s cards: {said} {no} {after.files()}')
        print(f'the card: a save, a listing and a load leave the same card and send the same, '
              f'and the page reads and makes the cards that tools/card.py does')
        cpm(path, machine, clone)
        z80(path, machine, clone)
        if 'zork' in there:
            zork(path, machine)
        apple1(path, machine)
        if '6502' in there:
            kim1(path, machine)
            cpm65s(path, machine)
        if 'pascal' in there:
            pascal(path, machine)
        if '6809' in there:
            flex(path, machine, clone)
        if 'pdp11' in there:
            pdp11(path, machine)
        if 'pdp8' in there:
            pdp8(path, machine)


if __name__ == '__main__':
    main()
