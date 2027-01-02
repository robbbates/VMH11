/* Does every ROM do the same, whatever is in RAM when it starts? On a real machine that is what the ROM bank before it left there, or what the power brought.
   Each ROM is started on the page's machine, with the page's card, and a few lines are typed. That is done once with random bytes in RAM, and then with eight mixtures
   of pages full of 0, 1 and $FF, for it is the zeros and ones that a program takes for a note of its own. What it prints has to be the same each time.

       NODE_PATH=$(npm root -g) node tools/test_junk.js             a minute
       NODE_PATH=$(npm root -g) node tools/test_junk.js OLD.html    another page

   It was written after Zork, on 1 January 2027: it looked at a note of its own before it had cleared it, and left out a part of the story if BASIC had been there before.
   Then the same with the page that Esc shows at the start, and a number on it.
   Of the four computers in ROM bank 11 it is the Apple 1. Reversi and chess are only started, for they think against a clock and with a number drawn by lot. */
const path = require('path');
const { chromium } = require('playwright');
const PAGE = path.resolve(process.argv[2] || path.join(__dirname, '..', 'simulator', 'index.html'));

const inThePage = () => {
  const TYPED = { 0: 'TETRIS\x0f\x12\x0c', 1: 'LOAD "GUESS"\rLIST\r', 2: '3+4\r(1 to: 9) select: [:x | x isPrime]\r', 4: '(load "HANOI")\r(hanoi 2)\r', 5: 'INCLUDE QUEENS.FTH\r: SQ DUP * ; 7 SQ .\r',
    6: '[zebra].\rX is 2+3.\r', 8: '2ls\rdir\r', 9: 'DIR\r', 10: '12,31,26\rCAT\r', 11: '1FF00.FF0F\r', 13: 'DIR\r', 16: '1look\rinventory\r', 24: '\x1b', 26: '\x1b', 27: '\x1b', 28: '2=3*4\rs30\r', 29: '\x1b' };
  // and the page that Esc brings as the very first key, with one of its numbers
  const ESC = { 0: '8', 1: '2', 2: ' 8', 3: '6', 4: '6', 5: '7', 6: '5', 9: '5', 10: '1', 11: '1', 13: '2', 15: '6' };
  // (ROM bank 11: its Apple 1. The KIM-1 shows what is in RAM, as it should. Of the PET tools/test_pet.py sees it: what it sends first depends on what was there, and its screen does not)
  const FIRST = { 2: 30e6, 6: 90e6 };                                 // steps until it is ready. Smalltalk and Prolog take longer
  const names = JSON.parse(document.getElementById('roms').textContent).map(r => r.name);
  const run = (bank, fill, typed) => {
    const m = new vmh11.constructor(); m.rom = vmh11.rom; m.card.sectors = new Map(vmh11.card.sectors); m.bank = bank; m.powerUp(); fill(m.ram);
    const text = [], go = n => { const end = m.steps + n; while (m.steps < end) { m.run(Math.min(end, m.steps + 100000)); text.push(...m.out); m.out = []; } };
    const quick = bank === 18 || bank === 19;
    go(quick ? 3e6 : FIRST[bank] || (bank === 15 && typed !== TYPED[bank] ? 30e6 : 14e6));
    for (const c of typed || '') { m.type([c.charCodeAt(0)]); go(c === '\r' ? 6e6 : c === '\x1b' && typed !== TYPED[bank] ? 9e6 : 3e5); }
    if (!quick) go(typed === TYPED[bank] ? 6e6 : 25e6);
    return text.map(b => String.fromCharCode(b)).join('');
  };
  const mixed = n => ram => { let x = n * 7919 + 13; for (let p = 0; p < 256; p++) { x = x * 1103515245 + 12345 & 0x7FFFFFFF; ram.fill([0, 255, 1, 0][x >> 16 & 3], p * 256, p * 256 + 256); } };
  const wrong = []; let count = 0;
  names.forEach((name, bank) => {
    if (!name || name === 'PDP-11/40') return;                 // (the PDP-11 has no disk here)
    count++;
    for (const typed of [TYPED[bank], ESC[bank] ? (bank === 11 ? '1' : '') + '\x1b' + ESC[bank] : null]) {
      if (typed === null) continue;
      const first = run(bank, () => {}, typed);
      if (typed !== TYPED[bank] && !/A number, or Esc/.test(first)) { wrong.push(`ROM bank ${bank}, ${name}: Esc did not bring the page`); continue; }
      for (let n = 1; n <= (typed === TYPED[bank] ? 8 : 4); n++) {
        const now = run(bank, mixed(n), typed); let i = 0;
        if (now === first) continue;
        while (now[i] === first[i]) i++;
        wrong.push(`ROM bank ${bank}, ${name}, with mixture ${n}${typed === TYPED[bank] ? '' : ' and Esc'}: after ${i} letters comes ${JSON.stringify(now.slice(i, i + 40))}, and not ${JSON.stringify(first.slice(i, i + 40))}`);
        break;
      }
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
