#!/usr/bin/env node
/* Test the test ROM (test.asm) on the simulator page's machine: everything that a good board shows,
   every line of the menu, the card, and the rule that each part leans only on what is proved.

       node tools/test_rom.js [out.txt]

   It takes a few seconds. What the machine said goes in out.txt. tools/break.py is the other test: it breaks the board. */
'use strict';
const fs = require('fs'), path = require('path');
const root = path.join(__dirname, '..');
const { Machine, BANK } = require(path.join(root, 'simulator/machine.js'));
const FLASH = fs.readFileSync(path.join(root, 'banks/shared/flash.bin'));
const source = fs.readFileSync(path.join(root, 'banks/workshop/test/test.asm'), 'latin1');
const names = {};                                                       // the labels, from the listing
for (const l of fs.readFileSync(path.join(root, 'banks/workshop/test/test.lst'), 'latin1').split('\n')) {
  const m = /^([0-9A-F]{4})  (?:[0-9A-F]{2} )* +([A-Z_][A-Z0-9_]*):/.exec(l);
  if (m) names[m[2]] = parseInt(m[1], 16);
}
const ALU = ['LDA', 'AND', 'OR', 'XOR', 'ADD', 'ADC', 'SUB', 'SBB'];
let log = '', faults = 0;
const check = (what, ok, saw = '') => {
  if (!ok) { faults++; console.log(`FAIL  ${what}${saw === '' ? '' : ': ' + JSON.stringify(saw).slice(0, 300)}`); }
  log += `${ok ? 'ok   ' : 'FAIL '} ${what}\n`;
};
// PC4 to PC13 say which test it was, so each loop that a part stops in begins at 16 bytes of its own
const stops = Object.keys(names).filter(n => n.startsWith('S_'));
check('there are places to stop', stops.length > 30, stops.length);
for (const n of stops) check(`${n} is at an address of its own`, names[n] % 16 === 0, names[n].toString(16));

function board(card) {
  const m = new Machine();
  m.rom.set(FLASH); m.bank = 28; m.powerUp();
  if (card) m.card.format(); else if (card === null) m.card.put(false);
  return m;
}
/* Run until it waits for a key: the line has been quiet for a while, whatever the machine does */
function until_quiet(m, limit = 60e6, quiet = 7e6) {
  let last = m.steps, sent = m.out.length;
  for (const end = m.steps + limit; m.steps < end && m.steps < last + quiet;) {
    m.run(m.steps + 20000);
    if (m.out.length !== sent || m.unsent()) { sent = m.out.length; last = m.steps; }
  }
  const text = Buffer.from(m.out).toString('latin1'); m.out = [];
  log += text.replace(/U{20,}/g, 'UUU...') + '\n----\n';
  return text;
}
const ask = (m, keys, ...more) => { m.send(Buffer.from(keys, 'latin1')); return until_quiet(m, ...more); };

// ---- what a good board shows
const m = board(true);
const first = until_quiet(m);
const GOOD = `\r\n\nVMH11 test ROM\r\n2 Good so far, with no RAM\r\n3 RAM: lines and cells good\r\n3 RAM .... good. \r\n4 The machine good. \r\n5 The serial line good. \r\nAll good\r\n`;
{ const pass = m.steps; log += `reset to the menu, and quiet: ${pass} steps\n`; }
check('from reset to "All good"', first.startsWith('U'.repeat(57) + GOOD) || first.replace(/^U+/, '').startsWith(GOOD), first);
check('57 to 60 of the letter U', /^U{57,60}\r/.test(first), first);
check('it waits on page $07', m.pc >> 8 === 7, m.pc);

// ---- the menu
check('r', ask(m, 'r') === 'r\r\n3 RAM .... good. \r\n> ');
check('m', ask(m, 'm') === 'm\r\n4 The machine good. \r\n> ');
check('s', ask(m, 's') === 's\r\n5 The serial line good. \r\n> ');
check('another key shows the menu', ask(m, 'x').includes('k keys  f flow'));
let t = (m.send([97]), m.run(m.steps + 60e6), ask(m, 'q'));
check('a: passes are counted, and a key ends it', /Pass 00001, faults 00000: 3 RAM .... good. 4 The machine good. 5 The serial line good. \rPass 00002[^]*\r\n> $/.test(t), t);
t = ask(m, 'k') + ask(m, 'Az') + ask(m, '\x1b');
check('k', t === 'k\r\nType. Esc ends\r\nA41 z7A \r\n> ', t);
const page = 'The quick brown fox jumps over the lazy dog. 0123456789\r\n'.repeat(40);
t = ask(m, 'f'); m.lost = 0;
t = ask(m, page);
check('f: a paste of 2,280 letters comes back whole, with flow control', t === page && m.lost === 0, t.slice(0, 80) + ` lost ${m.lost}`);
Object.defineProperty(m, 'stop', { get: () => false, set() {}, configurable: true });   // (a terminal that doesn't mind RTS)
t = ask(m, page.slice(0, 600));
check('f: without it, letters are lost and there is a #', t.includes('#') && m.lost > 0, t);
delete m.stop; m.stop = false;
check('f: Esc ends', ask(m, '\x1b').endsWith('\r\n> '));
t = (m.send([117]), m.run(m.steps + 100000), ask(m, 'q'));
check('u: no gaps between the letters', /^u\r\nU{150,170}\r\n> $/.test(t), t);

t = ask(m, 'h');
check('h: eight bytes, and the UART is not one of them', /^h\r\nFEF0: ([0-9A-F]{2} ){8}\r\n\r\n> $/.test(t), t);
m.scr = 0x5C;
check('h: the UART does not answer there', !ask(m, 'h').includes('5C'));

// ---- the card's pins: what is on the wires when each line is on the screen (1 is high)
t = ask(m, 'p');
const pins = [['4 5 6 all high', [1, 1, 1]], ['4 MOSI low, 5 6 high', [0, 1, 1]], ['5 SCK low, 4 6 high', [1, 0, 1]], ['6 CS low, 4 5 high', [1, 1, 0]]];
for (const [name, want] of pins) {
  check(`p: ${name}`, t.includes(name) && t.includes('3 MISO reads high') && String([m.card.mosi, m.card.clk, m.card.cs]) === String(want), [t, m.card.mosi, m.card.clk, m.card.cs]);
  t = ask(m, ' ');
}
const msr = m.card.msr; m.card.msr = () => 0x80;
check('p: MISO low', ask(m, ' ').includes('3 MISO reads low'));
m.card.msr = msr;
check('p: Esc ends', ask(m, '\x1b').endsWith('\r\n> '));

// ---- the card. Its wrong list says if it was driven in a way that the standard does not allow
const changed = (card, before) => {                                     // the sectors that are not what they were
  const all = new Set([...card.sectors.keys(), ...before.keys()]), zero = Buffer.alloc(512);
  return [...all].filter(n => Buffer.compare(Buffer.from(card.sectors.get(n) || zero), Buffer.from(before.get(n) || zero)));
};
const keep = card => new Map([...card.sectors].map(([n, d]) => [n, Uint8Array.from(d)]));
{
  const m = board(true);
  m.card.write('A.TXT', Buffer.from('a file\r\n')); m.card.wrong = [];
  const before = keep(m.card);
  until_quiet(m);
  check('w before c', ask(m, 'w') === 'w\r\nc first\r\n\r\n> ');
  t = ask(m, 'c');
  check('c: every answer, as bytes', /^c\r\n0: 01 \r\n8: 01 00 00 01 AA \r\n41: 00 after \$04 tries\r\n58: 00 C0 FF 80 00 \r\nSector 0: ([0-9A-F]{2} ){16}\r\nAs the other ROMs do it: good, and it is ours\r\n\r\n> $/.test(t), t);
  check('c writes nothing', !changed(m.card, before).length);
  t = ask(m, 'w');
  check('w asks', t === 'w\r\nWrite to sector $10? y ', t);
  check('w: no', ask(m, 'n').endsWith('\r\n> ') && !changed(m.card, before).length);
  ask(m, 'w'); t = ask(m, 'y');
  check('w: yes', t.includes('Written, read back, and the same'), t);
  check('w wrote sector 16 and no other', String(changed(m.card, before)) === '16', changed(m.card, before));
  const d = m.card.sectors.get(16);
  check('w: what is in it', d.every((b, i) => b === ((i & 255) ^ 16 ^ (i > 255 ? 255 : 0))));
  for (let i = 0; i < 241; i++) { m.send(Buffer.from('w')); until_quiet(m, 60e6, 1.5e6); m.send(Buffer.from('y')); t = until_quiet(m, 60e6, 2.5e6); }
  const all = changed(m.card, before).sort((a, b) => a - b);
  check('w, 242 times: only sectors 16 to 255', all.length === 240 && all[0] === 16 && all[239] === 255 && t.includes('the same'), [all.length, all[0], all[239], t]);
  check('the file is still there', Buffer.from(m.card.read('A.TXT')).toString() === 'a file\r\n');
  m.card.byte_ = m.card.write;                                          // now a card that is not ours takes its place
  m.card.sectors = new Map([[0, new Uint8Array(512).fill(0x55)]]); m.card.power();
  const other = keep(m.card);
  t = ask(m, 'w');
  check('w: a card that was changed for one that is not ours', t.includes('not ours') && !t.includes('Write to'), t);
  check('  and nothing was written', !changed(m.card, other).length);
  check('c: not ours', ask(m, 'c').includes('Sector 0: 55 55 55'), t);
  check('w after that', ask(m, 'wy').includes('c first') && !changed(m.card, other).length);
  m.card.put(false);
  t = ask(m, 'c');
  check('c: no card', t === 'c\r\n0: FF No card\r\n\r\n> ', t);
  check('the card was driven as the standard says', !m.card.wrong.length, m.card.wrong);
}
{ // a sector that does not come back as it was written
  const m = board(true); until_quiet(m); ask(m, 'c');
  const set = m.card.sectors.set.bind(m.card.sectors);
  m.card.sectors.set = (n, d) => { if (n >= 16) { d = Uint8Array.from(d); d[300] ^= 4; } return set(n, d); };
  t = ask(m, 'w') + ask(m, 'y');
  check('w: one bit comes back wrong', t.includes('It came back different'), t);
}

// ---- The rule. Go one instruction at a time from reset, and see what each part uses. And from there to the menu: is there any
//      instruction that is never tried?
{
  const m = board(true), ran = new Set();
  const parts = ['1 up to the first jump', '2 the jumps and the ALU', '2 the UART', '2 the line of words, 3 the lines and the cells', '3 INC and DEC'];
  const uses = parts.map(() => new Set());
  const COND = ['JMP', 'JCZ', 'JZ', 'JNZ', 'JC', 'JNC', 'JN', 'JNN'];
  // each code, as gal/steps.txt writes its instruction
  const written = [];
  for (const [, a, b, name] of fs.readFileSync(path.join(__dirname, '../gal/steps.txt'), 'utf8').split('\nCODES\n')[1].matchAll(/^\$(\w\w)(?:-\$(\w\w))?\s+\S+\s+\S+\s+(.*?)\s{2,}/gm)) for (let c = parseInt(a, 16); c <= parseInt(b || a, 16); c++) written[c] = name;
  const kind = (op, operand) => {
    const f = op & 7, name = written[op], where = operand >= 0xF8 ? 'UART' : operand >= 0xF0 ? 'header' : operand < 0x10 ? 'register' : 'RAM';
    if (op >= 0x80) return 'register: ' + op.toString(16);
    switch (name) {
      case 'op A': return 'A to ALU ' + ALU[f];
      case 'op #n': return '# to ALU ' + ALU[f];
      case 'op M+': return 'M+ to ALU ' + ALU[f];
      case 'op cell': return 'read ' + where;
      case 'INC cell': case 'DEC cell': return 'INC, DEC ' + where;
      case 'opS cell': return 'opS ' + where;
      case 'Jcc label': return 'jump ' + COND[f];
      case 'Jcc label (short)': return 'short jump ' + COND[f];
      case 'STA cell': return 'store ' + where;
      case 'CALL X': return operand === names_R_NO ? 'GO' : 'CALL';
      case 'LML cell': return 'MAR from ' + where;
    }
    return { 'LML A': 'A to MAR', 'LML #n': '# to MAR', 'LML #n,#p': '# to MAR', 'LMH A': 'A to MAR', 'LMH #n': '# to MAR', 'STA M+': 'store M+', 'STI #n': 'store # M+', 'INM': 'INM' }[name] || 'other: ' + (name || op.toString(16));
  };
  const names_R_NO = 0xC8;
  let part = 0;
  while (m.pc !== names.START && m.steps < 3e6) {
    const op = m.rom[28 * BANK + m.pc], use = kind(op, m.rom[28 * BANK + m.pc + 1]);
    if (part === 0 && /jump/.test(use)) part = 1;
    if (m.pc === names.UART) part = 2;
    if (m.pc === names.WORDS) part = 3;
    if (m.pc === names.INCS) part = 4;
    uses[part].add(use); ran.add(op);
    m.run(m.steps + 1);
  }
  check('it comes to START', m.pc === names.START, m.pc);
  parts.forEach((name, i) => { log += `part ${name}: ${[...uses[i]].sort().join(', ')}\n`; });
  const only = (what, i, allowed) => {
    const more = [...uses[i]].filter(u => !allowed.some(a => u === a || a.endsWith('*') && u.startsWith(a.slice(0, -1))));
    check(what, !more.length, more);
  };
  const NO_RAM = ['# to ALU*', 'A to ALU*', 'jump *', 'short jump *', 'GO', 'store UART', 'read UART'];
  only('part 1 uses numbers into A, stores into the UART, and nothing else but the count', 0, ['# to ALU LDA', 'store UART', 'A to ALU OR', 'read UART', '# to ALU ADD']);
  only('part 2 up to the UART: no RAM', 1, NO_RAM);
  only('part 2, the UART: no RAM', 2, [...NO_RAM, 'read header']);
  only('part 3 up to the cells: no register, no call, no block, no opS, INC or DEC', 3, [...NO_RAM, 'store RAM', 'read RAM', 'store M+', 'store # M+', 'M+ to ALU*', '# to MAR', 'A to MAR', 'MAR from UART']);
  only('INC and DEC, before the text needs them', 4, [...NO_RAM, 'store RAM', 'read RAM', 'INC, DEC RAM']);

  for (const end = m.steps + 20e6; m.steps < end && !(m.pc >= names.WAITS && m.pc < names.WAITS + 7);) { ran.add(m.rom[28 * BANK + m.pc]); m.run(m.steps + 1); }
  const steps = fs.readFileSync(path.join(root, 'gal/steps.txt'), 'latin1').split('\nCODES\n')[1], codes = [];
  for (const l of steps.split('\n')) {
    const c = /^\$([0-9A-F]{2})(?:-\$([0-9A-F]{2}))? +\w/.exec(l);
    if (c) for (let i = parseInt(c[1], 16); i <= parseInt(c[2] || c[1], 16); i++) codes.push(i);
  }
  const never = codes.filter(c => !ran.has(c)).map(c => c.toString(16)), odd = [...ran].filter(c => !codes.includes(c)).map(c => c.toString(16));
  check(`all ${codes.length} codes run before "All good"`, codes.length === 244 && !never.length, never);
  check('and none that is not defined', !odd.length, odd);
}

fs.writeFileSync(process.argv[2] || path.join(require('os').tmpdir(), 'test_rom.txt'), log);
console.log(faults ? `${faults} wrong` : 'the test ROM on a good board: every line of it, the menu, the card and the rule: pass');
process.exit(faults ? 1 : 0);
