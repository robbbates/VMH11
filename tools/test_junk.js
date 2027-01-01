/* Does every ROM do the same, whatever is in RAM when it starts? On a real machine that is what the ROM bank before it left there, or what the power brought.
   Each ROM is started on the page's machine, with the page's card, and a few lines are typed. That is done once with random bytes in RAM, and then with eight mixtures
   of pages full of 0, 1 and $FF, for it is the zeros and ones that a program takes for a note of its own. What it prints has to be the same each time.

       NODE_PATH=$(npm root -g) node tools/test_junk.js             half a minute
       NODE_PATH=$(npm root -g) node tools/test_junk.js OLD.html    another page

   It was written after Zork, on 1 January 2027: it looked at a note of its own before it had cleared it, and left out a part of the story if BASIC had been there before.
   Left out: the Apple 1 and the KIM-1, which show what is in RAM, as they should. Reversi and chess are only started, for they think against a clock and with a number drawn by lot. */
const path = require('path');
const { chromium } = require('playwright');
const PAGE = path.resolve(process.argv[2] || path.join(__dirname, '..', 'simulator', 'index.html'));

const inThePage = () => {
  const TYPED = { 0: 'TETRIS\x0f\x12\x0c', 1: 'LOAD "GUESS"\rLIST\r', 2: '3+4\r(1 to: 9) select: [:x | x isPrime]\r', 4: '(load "HANOI")\r(hanoi 2)\r', 5: 'INCLUDE QUEENS.FTH\r: SQ DUP * ; 7 SQ .\r',
    6: '[zebra].\rX is 2+3.\r', 8: '2ls\rdir\r', 9: 'DIR\r', 10: '12,31,26\rCAT\r', 13: 'DIR\r', 16: '1look\rinventory\r', 24: '\x1b', 26: '\x1b', 27: '\x1b', 28: '2=3*4\rs30\r', 29: '\x1b' };
  const FIRST = { 2: 30e6, 6: 90e6 };                                 // steps until it is ready. Smalltalk and Prolog take longer
  const names = JSON.parse(document.getElementById('roms').textContent).map(r => r.name);
  const run = (bank, fill) => {
    const m = new vmh11.constructor(); m.rom = vmh11.rom; m.card.sectors = new Map(vmh11.card.sectors); m.bank = bank; m.powerUp(); fill(m.ram);
    const text = [], go = n => { const end = m.steps + n; while (m.steps < end) { m.run(Math.min(end, m.steps + 100000)); text.push(...m.out); m.out = []; } };
    const quick = bank === 18 || bank === 19;
    go(quick ? 3e6 : FIRST[bank] || 14e6);
    for (const c of TYPED[bank] || '') { m.type([c.charCodeAt(0)]); go(c === '\r' ? 6e6 : 3e5); }
    if (!quick) go(6e6);
    return text.map(b => String.fromCharCode(b)).join('');
  };
  const mixed = n => ram => { let x = n * 7919 + 13; for (let p = 0; p < 256; p++) { x = x * 1103515245 + 12345 & 0x7FFFFFFF; ram.fill([0, 255, 1, 0][x >> 16 & 3], p * 256, p * 256 + 256); } };
  const wrong = []; let count = 0;
  names.forEach((name, bank) => {
    if (!name || ['Apple 1', 'KIM-1', 'PDP-11/40'].includes(name)) return;      // (the PDP-11 has no disk here)
    count++;
    const first = run(bank, () => {});
    for (let n = 1; n <= 8; n++) {
      const now = run(bank, mixed(n)); let i = 0;
      if (now === first) continue;
      while (now[i] === first[i]) i++;
      wrong.push(`ROM bank ${bank}, ${name}, with mixture ${n}: after ${i} letters comes ${JSON.stringify(now.slice(i, i + 40))}, and not ${JSON.stringify(first.slice(i, i + 40))}`);
      break;
    }
  });
  return { wrong, count };
};

(async () => {
  const browser = await chromium.launch(), page = await browser.newPage();
  await page.goto('file://' + PAGE); await page.waitForTimeout(1500);
  const { wrong, count } = await page.evaluate(inThePage);
  await browser.close();
  console.log(wrong.length ? wrong.join('\n') : `${count} ROM banks print the same, whatever is in RAM when they start`);
  process.exit(wrong.length ? 1 : 0);
})();
