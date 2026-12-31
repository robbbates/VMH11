#!/usr/bin/env node
/* Does every ROM bank of flash.bin begin with a clean screen? (banks/shared/clean.asm)

       node tools/test_clean.js        some 20 seconds

   Each is switched on, with a card and without one, and RESET is pressed when it has talked for a while. Each time Escape and c have to come before
   anything else, and before the card has been asked anything. Behind them no line may be empty: that was to get away from what the last ROM left.
   The test ROM and the three free runs are the exceptions: docs/power-up.md reads what the first one says, and the others have no UART. */
'use strict';
const fs = require('fs'), path = require('path');
const root = path.join(__dirname, '..');
const { Machine } = require(path.join(root, 'simulator/machine.js'));
const FLASH = fs.readFileSync(path.join(root, 'banks/shared/flash.bin'));
const EXCEPT = { 28: 'the test ROM', 29: 'a free run', 30: 'a free run', 31: 'a free run' };
let faults = 0;
for (let bank = 0; bank < 32; bank++) {
  if (bank in EXCEPT || FLASH.subarray(bank * 16384, bank * 16384 + 16384).every(b => b === 0xFF)) continue;
  const wrong = new Set(); let says = '';
  for (const card of [true, false]) {
    const m = new Machine();
    m.rom.set(FLASH); m.bank = bank; m.powerUp();
    if (card) m.card.format(); else m.card.put(false);
    for (const when of ['at power-on', 'after RESET']) {
      const where = `${when}, ${card ? 'with a card' : 'with no card'}`;
      if (when === 'after RESET') m.reset();
      m.out = [];
      m.run(m.steps + 60);                                      // the UART is set up in 26 steps or so, and storing the two letters takes 10
      const soon = m.out[0] === 27;                             // (the c waits behind it: a letter takes 640 steps on the line)
      m.run(m.steps + 1000);
      if (!soon || !Buffer.from(m.out).toString('latin1').startsWith('\x1bc')) wrong.add(`${where} it begins with ${JSON.stringify(Buffer.from(m.out).toString('latin1'))}`);
      m.run(m.steps + 12e6);
      const text = Buffer.from(m.out.slice(2)).toString('latin1');
      if (/^[\r\n]/.test(text)) wrong.add(`${where} the first line is empty: ${JSON.stringify(text.slice(0, 60))}`);
      if (text.includes('\x1bc')) wrong.add(`${where} it clears twice`);
      if (when === 'at power-on' && card) says = text.slice(0, 50);
    }
  }
  faults += wrong.size;
  console.log(`${String(bank).padStart(2)}  ${wrong.size ? 'WRONG' : 'right'}  ${JSON.stringify(says)}`);
  for (const w of wrong) console.log(`           ${w}`);
}
console.log(faults ? `${faults} WRONG` : 'All right');
process.exit(faults ? 1 : 0);
