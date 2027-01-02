#!/usr/bin/env node
/* The simulator page itself, in a browser: CP/M, the card's buttons, visits to BASIC and Lisp, and Zork.

       node tools/test_page.js             (needs node, and Playwright with its Chromium)
       node tools/test_page.js --test      only the test ROM, number 9 below
       node tools/test_page.js --pascal    only the p-System, number 13
       node tools/test_page.js --flex      only FLEX, number 15
       node tools/test_page.js --prolog    only Prolog, number 22
       node tools/test_page.js --smalltalk only Smalltalk, after number 22
       node tools/test_page.js --mine      only a person's own files, number 16
       node tools/test_page.js --unix      only the PDP-11, number 20
       node tools/test_page.js --os8       only the PDP-8, number 23
       node tools/test_page.js --elf       only the 1802, number 24. --elf=os and --elf=games are its two halves, which can run side by side
       node tools/test_page.js --apple1    only the Apple 1, the file manager and a benchmark, number 11
       node tools/test_page.js --kim1      only the KIM-1, number 19
       node tools/test_page.js --pet       only the PET, number 32
       node tools/test_page.js --cpm65     only CP/M-65
       node tools/test_page.js --chip8     only CHIP-8, number 21
       node tools/test_page.js --zx81      only the ZX81, number 26
       node tools/test_page.js --riscv     only the RISC-V, number 31
       node tools/test_page.js --games     only Reversi and chess, number 25
       node tools/test_page.js --basic     only BASIC, number 17
       node tools/test_page.js --forth     only Forth, number 24
       node tools/test_page.js --edit      only the text editor, number 18
       node tools/test_page.js --sheet     only the spreadsheet, number 27
       node tools/test_page.js --calc      only the calculator, number 28
       node tools/test_page.js --term      only the terminal, number 29
       node tools/test_page.js --files     only the file manager, in number 7
       node tools/test_page.js --howto     only the page that Esc shows at the start, number 29: the languages
       node tools/test_page.js --howto-computers     and the computers
       node tools/test_page.js --trek      and TREK.BAS read into Tiny BASIC from the menu: 4 minutes more

   tools/test_simulator.py holds the page's machine against the model. This is the rest of the
   page: its buttons, its lists and its files, as a person would use them.

   1. CP/M starts when the +8 toggle is set, and DIR lists drive A:.
   2. The menu's "ASM, LOAD and run HELLO" types three commands, and the program runs.
   3. A file from the PC goes on to drive A:, and CP/M types it and copies it.
   4. The copy, and PIP.COM, come off the drive as files, byte for byte. The drive comes off as
      an image, and the whole card says how big it would be before it makes one.
   5. BASIC saves a program, CP/M is visited, and BASIC loads the program again.
   6. Lisp: the +4 toggle chooses it, a program from the menu is typed in and runs, Save brings back
      what is defined by way of the card, and a .LSP file that is opened chooses Lisp and runs.
   7. The page is opened again: the card is as it was left.
   8. Zork: the +16 toggle chooses it, and its list is the three stories on the card. Zork I
      is picked and played for ten moves, and saved. The page is opened again, the game is
      restored and carried on. The saved game comes off the card as a file. A story file from
      the PC is put on the card and started, and two files that are no stories are told so.
   9. The test ROM: it passes on the good board, each of its faults shows what it should, and the
      board is whole again in another ROM bank.
   10. A phone, upright and sideways: the screen is under the title bar and does not move when the
      box that brings the keyboard up takes the focus, with Zork running too.
   11. The Apple 1 from its menu: the monitor, BASIC, a B8Script program. The file manager lists the card, and the
      +16 toggle reaches the upper half of the flash.
   12. The Z80 in ROM bank 9, alone with --z80: BBC BASIC, B8SZ and Lite from its menu, and drive A: again after Lite's drive D:.
      With your own Turbo Pascal in banks/computers/cpm-disk/ext/turbo/: its files are opened one by one, set up and started.
   13. The p-System: the +2 and +1 toggles choose it. A program is typed in the editor, run and filed, and is there after
      the page is opened again. A program from the menu is compiled and run. A .PAS file from the PC goes on to unit 9 and
      runs, and comes off again. Unit 9's image comes off and goes back on.
   14. Nothing in the page moves: in every ROM bank each part has the same place and size, in three windows. And the table of ROM banks:
      a click chooses one, on a phone too.
   15. FLEX on the 6809: the +8 and +2 toggles choose it, and it asks for the date. CAT and BUILD from the menu; the file
      BUILD made comes off drive 1, and a file from the PC goes on and is listed. Drive 1's image comes off, the drive is
      formatted, and the image, opened as a .DSK, is drive 1 again. The card is as it was when the page is opened again.
      And on a phone: the screen and the menu fit.
   16. A person's own files: the page beside a folder VMH11-files, with a files.js as simulator/start.ps1 writes it. Each ROM
      lists its own, and not what the page has. A BASIC program runs, and two disks go on FLEX's drives 1 and 2. What FLEX writes
      on one is there when the page is opened again, and the drive is the page's again when the disk is gone from the folder.
   17. BASIC in ROM bank 1: the +1 toggle chooses it and it says so. TEMPS from its menu runs, PRINT 10/4 shows 2.5, and one
      of the games of 1978 starts. (16 also finds a person's .BAS in its list.)
   18. The text editor in ROM bank 26: the toggles choose it and it lists the card. A program is typed with the keys that a
      browser has, saved, and loaded and run by B8Script. RESET with a text that is not saved brings it back. A file from the PC
      goes on the card and opens. And on a phone, upright and sideways: all of the screen is seen, and its buttons write, save and undo.
   A ROM that is in no ROM bank is left out.
   19. The KIM-1: a click on the panel's keys, and the same keys typed here. The list presses a first program in, and it is stopped and
      stepped. Hex is pasted. Lunar Lander and BASIC come off the card, a program is saved there, and a tape from the PC goes on and is
      loaded. The panel is unplugged, and the terminal does its work. And on a phone the keys are big enough.
   20. The PDP-11: with no disk the page says what is missing, and where to get it, and so does the ROM. The page beside a folder
      VMH11-files with a small disk of ours in unix: it is on drive 0 by itself, and runs. It is packed as a .gz, and the page unpacks it. The
      drive's image comes off the same, is opened again on drive 1, and is there when the page is opened again. A file that is no disk is
      told so. If you have fetched MINI-UNIX for tools/test_pdp11.py, it is started from the menu, and it writes a file, which is there when the page
      is opened again; and Format gives back the disk of the folder.
   21. CHIP-8: the +16 and +1 toggles choose it, and it lists the card's 50 games. One is picked from the menu and plays. The page draws the dots
      that the machine has in its memory, and no gap shows between two that are lit. Keys are held here and are down there, two at once too. The
      other characters, the list again, a file from the PC that starts and one that is too long. And on a phone, upright and sideways: the dots
      are big enough, the 16 keys can be touched, and all of it fits.
   22. Prolog: the +4 and +2 toggles choose it. A program from the menu goes on the card and is read, and answers. ; gives the next answer. Save
      brings back what it knows, and a .PL file that is opened chooses Prolog and is read. Ctrl-C stops a question that would never end. And on a phone.
   23. The PDP-8: OS/8 comes to its dot by itself. The list runs a program in FORTRAN and one in BASIC. A key is taken back with Backspace. A
      file is copied, and is there when the page is opened again. The drive's image comes off, and goes on drive 1. A disk of a person's own in
      VMH11-files/os8 is on drive 0 in place of the page's, and when it is gone, or after Format, the page's is back. And a phone.
   24. Forth: the +4 and +1 toggles choose it. A word is made at its prompt, and is there after Reset. Tetris comes from the menu and is played,
      with bricks that go to the left; Life is stopped by a key; the block editor writes a block that LOAD runs, and it is there when the page is
      opened again. A .FS file from the PC goes on the card and runs. An arrow key moves in the editor. And on a phone Tetris fits, and its
      buttons are there.
   25. Reversi and chess: each thinks on your time, and a whole game is played, a move of the dots each time. On a phone, upright and sideways, four
      moves with the keys beside the screen.
   26. The ZX81: the +8, +4, +2 and +1 toggles choose it. PRINT is typed with its one key, and a program runs and is stopped with BREAK. Its list has
      the programs on the card: one that starts by itself, and one that RUN is typed for. A key is down as long as it is held. A .P file from the
      PC starts, and a file that is none is told so. And on a phone, upright and sideways: the keys for games are there and work.
   27. The spreadsheet in ROM bank 27: BUDGET.CSV is opened, a number is changed, and the sums change. That is taken back, and done again. The menus put a row in
      and take it out. RESET, and the sheet is there. A block is copied.
      It is saved, and comes off the card as a file with its formulas. A .CSV file from the PC chooses this ROM, and opens. On a phone, upright and
      sideways, all of it is seen, and its buttons work.
   28. The calculator: a sum is typed, its own buttons are clicked, one of each kind, an example of each layout is picked from the list, and its answer is
      the manual's. RESET, and M is there. On a phone, upright and sideways, its buttons are tapped, and so are those beside the screen.
   29. The page that Esc shows when a ROM has just started, in six languages and eight computers: its line, a number on it, another key, the menu, and a phone's Esc button.
   30. The terminal in ROM bank 29: the BBS and the Linux machine that are in the page are called, and each of their screens is the same here as in the machine's own copy. The
      menus open over one and it comes back. vi scrolls and writes, less and top end. One that the page can't call is told so. The other ROM banks have no second UART. And on a phone.
   31. The RISC-V: the +16 and +4 toggles choose it, and it lists the card's programs. One is picked from the menu, one is started by its name and ended with
      Ctrl-C. 2048 takes the arrows, a QR code is drawn, and C4 compiles a program if it is there. A .C file from the PC goes on the card, and a .RV file starts. A file that is neither is told so.
   32. The PET: BASIC from its keys, a program that is saved, and loaded after RESET, and that RESET leaves alone. Each of its signs is drawn, and UTF-8 draws the same. The list starts
      LIFE. A .PRG from the PC starts, and a ROM from there is told which are missing. 25 lines there, and 24 at the Apple 1 again. And on a phone.
*/
const fs = require('fs'), os = require('os'), path = require('path'), zlib = require('zlib');
const { execFileSync } = require('child_process');
const { chromium, devices } = require('playwright');

const PAGE = 'file://' + path.resolve(__dirname, '..', 'simulator', 'index.html');
const TMP = fs.mkdtempSync(path.join(os.tmpdir(), 'vmh11-'));
const wrong = what => { throw new Error(what); };

(async () => {
  const browser = await chromium.launch(process.env.CHROMIUM ? { executablePath: process.env.CHROMIUM } : {});   // (CHROMIUM: a Chromium of your own)
  const context = await browser.newContext({ viewport: { width: 1280, height: 900 }, acceptDownloads: true });
  const page = await context.newPage();
  const errors = [];
  page.on('pageerror', e => errors.push(e.message));
  const screen = () => page.evaluate(() => [...document.querySelectorAll('#screen div')].map(d => d.textContent.trimEnd()).join('\n').trimEnd());
  const until = async (what, test, ms = 60000) => {       // returns how long it took
    const from = Date.now();
    while (Date.now() - from < ms) { if (test(await screen())) return Date.now() - from; await page.waitForTimeout(100); }
    wrong(`the screen never showed ${what}:\n${await screen()}`);
  };
  const shows = (text, ms = process.argv.includes('--chip8') ? 15000 : undefined) => until(JSON.stringify(text), s => s.includes(text), ms);
  const prompt = (ms) => until('the prompt', s => /[A-D]>$/.test(s), ms);
  const type = async text => { await page.keyboard.type(text); await page.keyboard.press('Enter'); };
  const said = () => page.textContent('#say');
  const saidSoon = async test => {                    // (the page reads a file in its own time)
    for (let i = 0; i < 50 && !test(await said()); i++) await page.waitForTimeout(100);
    return test(await said());
  };
  const listed = () => page.evaluate(() => [...document.querySelectorAll('#cardfiles option')].map(o => o.textContent));
  const saved = async click => {
    const [d] = await Promise.all([page.waitForEvent('download'), click()]);
    const to = path.join(TMP, d.suggestedFilename());
    await d.saveAs(to);
    return [d.suggestedFilename(), fs.readFileSync(to)];
  };
  // Set the toggles for ROM bank n, as a hand would: only those that have to change. Then the page has to say what is in it
  const toggles = async (n, name, p = page) => {
    const now = Number((await p.textContent('#bank')).match(/^ROM bank (\d+): /)[1]);
    for (let i = 0; i < 5; i++) if ((now ^ n) >> i & 1) await p[p === page ? 'click' : 'tap'](`#sw${i + 2}`);
    if (await p.textContent('#bank') !== `ROM bank ${n}: ${name}`) wrong(`the toggles were set for ROM bank ${n}, ${name}, and the page says ${await p.textContent('#bank')}`);
  };
  // ROM bank 11 is four computers, and its menu asks for a number: 1 the Apple 1, 2 the KIM-1, 3 the PET, 4 CP/M-65
  const six = async (number, p = page) => {
    await toggles(11, 'Apple 1, KIM-1, PET, CP/M-65', p);
    await p.waitForFunction(() => [...document.querySelectorAll('#screen div')].some(d => d.textContent.includes('RESET comes back here.')), null, { timeout: 5000 });
    await p.keyboard.press(number); await p.waitForTimeout(400);
  };
  const cpm = async () => { await toggles(9, 'CP/M on a Z80'); return until('A>', s => s.endsWith('A>')); };

  // Smalltalk: the +2 toggle chooses it. A line answers. Two programs run in their windows while the prompt answers, Ctrl-O and Ctrl-C reach the one that they are for.
  // All programs of the menu are read off the card and run, the ants on a phone with the two keys beside the screen, and a .ST file that is opened is read
  const smalltalk = async () => {
    const title = '- prompt.  Ctrl-O: another window.  Ctrl-C: stop -';
    await toggles(2, 'Smalltalk');
    await until("Smalltalk's prompt", s => /\n>\s*$/.test(s));
    if ((await page.evaluate(() => [...document.querySelectorAll('#prog optgroup')].map(g => g.label))).join() !== 'Smalltalk programs') wrong("the menu is not Smalltalk's");
    await type('20 factorial'); await shows('2432902008176640000');
    await type("[1 to: 5 do: [:i | i print]] fork: 'one'"); await shows('- one (ended) -');
    await type("[[true] whileTrue: [(Transcript ask: 'who? ') print]] fork: 'two'"); await until('two asks', s => /- one \(ended\) -+ - two -/.test(s) && s.includes('who? _'));
    await type('6 * 7'); await shows('\n42');
    await page.keyboard.press('Control+o'); await page.waitForTimeout(300); await type('Ada'); await shows("'Ada'");
    await page.keyboard.press('Control+c'); await shows('- two (ended) -');
    await type('Processor close'); await until('the plain prompt', s => /Processor close[\s\S]*\n>\s*$/.test(s));
    await type('Array edit: #sort'); await until('a method in the editor', s => s.startsWith('sort\n') && s.endsWith('Array   Esc menu'));
    await page.keyboard.press('Escape'); await shows('L  Leave it as it was'); await page.keyboard.type('l'); await until('the prompt again', s => /\nArray\n>\s*$/.test(s));
    await page.selectOption('#prog', 'smalltalk/PHIL'); await until('all have eaten', s => s.includes('All have eaten.') && s.includes(title), 60000);
    // Each of the others is chosen while the one before is still running, and has to get as far as its first picture or question
    const first = { ANIMALS: 'Does it live in the water?', ROOMS: 'You can go north, east.', LIFE: '###', ELIZA: 'what has been bothering you', FOUR: 'Your column?', MINES: 'Row and column?', MAZE: ' steps', BLACKJCK: 'Dealer:', QUEENS: 'Number 1', 'ANTS (fussy)': '- fussy ants -', TURING: 'State halt', SHOP: 'profits are' };
    const all = await page.evaluate(() => [...document.querySelectorAll('#prog optgroup option')].map(o => o.value.split('/')[1]));
    if (all.filter(n => !first[n]).join() !== 'ANTS,PHIL') wrong('a Smalltalk program that this test does not know: ' + all);
    const names = all.filter(n => first[n]);            // (at the machine's own speed that takes minutes, so four pages share them)
    await Promise.all([0, 1, 2, 3].map(async i => {
      const p = await (await browser.newContext({ hasTouch: true })).newPage(); p.on('pageerror', e => errors.push(e.message));
      await p.goto(PAGE); await p.waitForTimeout(500); await toggles(2, 'Smalltalk', p);
      for (const n of names.filter((_, k) => k % 4 === i)) {
        await p.selectOption('#prog', 'smalltalk/' + n);
        await p.waitForFunction(t => document.querySelector('#screen').textContent.includes(t), first[n], { timeout: 60000 }).catch(async () => wrong(`the screen never showed ${n}: ` + await p.textContent('#screen')));
      }
      await p.context().close();
    }));
    await toggles(0, 'B8Script'); await page.waitForTimeout(500);
    fs.writeFileSync(path.join(TMP, 'dog.st'), 'Class Dog Object name\nMethods Dog\n\tbark\n\t\t^\'wuff\'\n]\n');
    await page.setInputFiles('#file', path.join(TMP, 'dog.st'));
    await until('DOG read', s => /'DOG\.ST'\n+Smalltalk\n+>/.test(s)); await type('Dog new bark'); await shows("\n'wuff'");
    const p = await (await browser.newContext(devices['iPhone 13'])).newPage();
    await p.goto(PAGE); await p.waitForTimeout(500);
    await p.evaluate(() => document.body.classList.add('menu')); await toggles(2, 'Smalltalk', p); await p.evaluate(() => document.body.classList.remove('menu'));
    await p.selectOption('#prog', 'smalltalk/ANTS');
    const has = text => p.waitForFunction(t => document.querySelector('#screen').textContent.includes(t), text, { timeout: 60000 });
    await has('- ants -'); await p.waitForTimeout(3000);
    if (await p.evaluate(() => document.documentElement.scrollWidth > innerWidth)) wrong('on a phone, Smalltalk makes the page wider than the screen');
    if (process.env.SHOT) await p.screenshot({ path: process.env.SHOT });
    await p.locator('button:visible', { hasText: /^Other window$/ }).first().tap(); await p.waitForTimeout(500); await p.locator('button:visible', { hasText: /^Stop$/ }).first().tap(); await has('- ants (ended) -');
    await p.context().close();
    console.log('Smalltalk answers, two programs run beside its prompt, Ctrl-O and Ctrl-C reach the right one, all programs of the menu and a .ST file are read, and the ants run on a phone');
  };
  // 22. Prolog
  const untilIn = until;
  const prolog = async () => {
    const until = (what, test) => untilIn(what, test, 40000), shows = text => until(JSON.stringify(text), s => s.includes(text));      // (nothing here takes longer than 10 s, if the PC does nothing else)
    await toggles(6, 'Prolog');
    const starts = await until("Prolog's prompt", s => /\?-$/.test(s));
    if ((await page.evaluate(() => [...document.querySelectorAll('#prog optgroup')].map(g => g.label))).join() !== 'Prolog programs') wrong("the menu is not Prolog's");
    await page.selectOption('#prog', 'prolog/FAMILY.PL');
    await until('FAMILY read', s => /\[family\]\.\n+true\.\n+\?-$/.test(s));
    await type('grandparent(anna, Who).'); await shows('Who = greta');
    await page.keyboard.press(';'); await shows('Who = eva');
    await page.keyboard.press('Enter'); await until('the prompt after two answers', s => /Who = eva\.\n+\?-$/.test(s));
    await type('repeat, fail.'); await page.waitForTimeout(500); await page.keyboard.press('Control+c');
    await until('the prompt after Ctrl-C', s => /\?-$/.test(s.split('repeat, fail.')[1] || ''));
    await page.selectOption('#prog', 'prolog/TONGUE.PL');
    await until('TONGUE read', s => /\[tongue\]\.\n+true\.\n+\?-$/.test(s));
    await type('translate([duri, kesa, miron], E).'); await shows('E = ['); await page.keyboard.press('Enter');
    await page.selectOption('#prog', 'prolog/FAMILY.PL'); await until('FAMILY again', s => /\[family\]\.\n+true\.\n+\?-$/.test(s));
    const [name, data] = await saved(() => page.click('#save'));
    if (name !== 'FAMILY.PL' || !/parent\(anna, ?bert\)\./.test(data.toString())) wrong(`Save in Prolog gave ${name}: ${data.toString().slice(0, 200)}`);
    // every program of the menu is read. Somewhere on the way memory is full: then it starts afresh by itself, and reads that one again
    const all = await page.evaluate(() => [...document.querySelectorAll('#prog option')].map(o => o.value).filter(v => /^prolog/.test(v)));
    if (all.length < 21) wrong(`the menu has only ${all.length} Prolog programs`);
    for (const v of all) {
      const n = v.slice(7, -3).toLowerCase();
      await page.selectOption('#prog', v);
      await untilIn(`${n} read`, s => new RegExp(`\\[${n}\\]\\.\\n+true\\.\\n+\\?-$`).test(s), 40000);
    }
    await type('solve(mortal(X)).'); await shows('X = '); await until('the prompt after it', s => /\?-$/.test(s) || /socrates$/.test(s));
    await page.keyboard.press('Enter');
    await toggles(0, 'B8Script'); await page.waitForTimeout(500);
    fs.writeFileSync(path.join(TMP, 'pets.pl'), '% two pets\r\npet(rex).\r\npet(tom).\r\n');
    await page.setInputFiles('#file', path.join(TMP, 'pets.pl'));
    await until('PETS read', s => /\[pets\]\.\n+true\.\n+\?-$/.test(s));
    await type('findall(P, pet(P), L).'); await shows('L = [rex,tom]');
    const p = await (await browser.newContext(devices['iPhone 13'])).newPage();
    await p.goto(PAGE); await p.waitForTimeout(500);
    await p.evaluate(() => document.body.classList.add('menu')); await toggles(6, 'Prolog', p); await p.evaluate(() => document.body.classList.remove('menu'));
    await p.selectOption('#prog', 'prolog/MAP.PL');
    await p.waitForFunction(() => /\[map\]\.\s*true\./.test(document.querySelector('#screen').textContent), null, { timeout: 60000 });
    if (await p.evaluate(() => document.documentElement.scrollWidth > innerWidth)) wrong('on a phone, Prolog makes the page wider than the screen');
    if (process.env.SHOT) await p.screenshot({ path: process.env.SHOT });
    await p.context().close();
    console.log(`Prolog starts ${(starts / 1000).toFixed(1)} s after the toggles, all ${all.length} programs and a .PL file are read and answer, Ctrl-C stops it, Save brings back what it knows, and it runs on a phone`);
  };

  // 14. This one first, for it is quick, and finds what a new ROM, a new button or a longer name has pushed about
  const still = async () => {
    for (const viewport of [{ width: 1440, height: 900 }, { width: 1100, height: 760 }, { width: 800, height: 900 }]) {
      const p = await (await browser.newContext({ viewport })).newPage();
      await p.goto(PAGE); await p.waitForTimeout(700);
      const places = () => p.evaluate(() => Object.fromEntries([...document.querySelectorAll('header, header [id], #glass, #screen, #banks, #panel, #panel [id], #panel [data-ctl]')].filter(e => e.type !== 'file' && e.id !== 'probe').map(e => {
        const r = e.getBoundingClientRect(); return [e.id || e.dataset.ctl || e.tagName, [r.left, r.top, r.width, r.height].map(Math.round).join()]; })));
      const first = await places();
      for (let b = 1; b < 32; b++) {
        await p.evaluate(b => { for (let i = 0; i < 5; i++) { const t = document.getElementById('sw' + (i + 2)); if ((t.getAttribute('aria-checked') === 'true') !== !!(b >> i & 1)) t.click(); } }, b);
        await p.waitForTimeout(60);
        const now = await places(), moved = Object.keys(first).filter(k => first[k] !== now[k]);
        if (moved.length) wrong(`in a window ${viewport.width} wide, ROM bank ${b} moves ${moved.map(k => `${k} from ${first[k]} to ${now[k]}`).join('; ')}`);
      }
      await p.context().close();
    }
    for (const o of [{ viewport: { width: 1280, height: 900 } }, devices['iPhone 13'], devices['iPhone 13 landscape']]) {
      const p = await (await browser.newContext({ ...o })).newPage();
      await p.goto(PAGE); await p.waitForTimeout(700);
      await p.evaluate(() => document.body.classList.add('menu'));
      if (!await p.isVisible('#banks')) await p.click('#list');
      await p.click('#banklist button:text-is("BASIC")');
      if (await p.textContent('#bank') !== 'ROM bank 1: BASIC' || await p.getAttribute('#sw2', 'aria-checked') !== 'true') wrong('the table of ROM banks did not choose BASIC: ' + await p.textContent('#bank'));
      await p.context().close();
    }
    console.log('nothing moves from one ROM bank to another, and the table chooses one, on a phone too');
  };
  const everyPart = !process.argv.some(word => word.startsWith('--'));       // with a part's name, as in --z80, only that part
  if (everyPart || process.argv.includes('--still')) await still();       // (a minute)
  if (process.argv.includes('--still')) { await browser.close(); return; }

  // 29
  // Each ROM that has a page shows its line. Esc brings the page, a number starts a program, and after RESET another key is the program's own. The menu starts
  // one while the line stands there. And on a phone, upright and sideways, the button Esc does it
  const LINE = 'Esc: how this works';
  const howtoComputers = async () => {
    await page.goto(PAGE); await page.evaluate(() => localStorage.clear()); await page.reload(); await page.waitForTimeout(1200);
    // the computers start by themselves under the line, and only the very first key counts
    for (const [bank, name, number, says, ready] of [[3, 'UCSD Pascal', '6', '1: A1 B5 C8', 'Command:'], [9, 'CP/M on a Z80', '2', 'Guess five-letter words.', 'A>'], [10, 'FLEX on a 6809', '2', 'MINESWEEPER', 'DATE (MM,DD,YY)?'], [11, 'Apple 1', '5', 'Abandoned Farmhouse', '\\'],
      [11, 'KIM-1', '9', 'MEMORY SIZE?', 'Tab  teletype'], [11, 'PET', '4', 'THE TIME, AS 093000', 'READY.'], [11, 'CP/M-65', '6', 'ASM     COM', 'A>'], [13, 'OS/8 on a PDP-8', '2', 'ARE YOU CONTINUING', '\n.'], [15, 'ZX81', '6', 'WHATISIT?', 'this works']]) {
      if (bank === 11) { await toggles(9, 'CP/M on a Z80'); await six({ 'Apple 1': '1', 'KIM-1': '2', PET: '3', 'CP/M-65': '4' }[name]); } else await toggles(bank, name);
      await shows(name === 'ZX81' ? 'this works' : LINE); await shows(ready); await page.waitForTimeout(name === 'ZX81' ? 5000 : 1000);
      await page.keyboard.press('Escape'); if (name === 'PET') { await shows('To leave:'); await page.keyboard.press('Space'); }        // (it has two screens)
      await until(`the page of ${name}`, s => /\nA number, or Esc/.test(s));
      await page.keyboard.press(number); await until(`${name}: ${says}`, s => (s.includes(says) || s.replace(/ /g, '').includes(says)) && !/\nA number, or Esc/.test(s), 60000);
    }
    console.log('eight computers show their page for Esc, and a number on it starts a program');
  };
  const howto = async () => {
    await page.goto(PAGE); await page.evaluate(() => localStorage.clear()); await page.reload(); await page.waitForTimeout(1200);
    for (const [bank, name, number, says, menu, runs] of [[1, 'BASIC', '2', '222222', 'TEMPS', 'CELSIUS'], [2, 'Smalltalk', '8', 'Number 1', 'QUEENS', 'Number 1'], [4, 'Lisp', '6', 'Move disc 1 from a to c', 'HANOI', 'Move disc 1 from a to c'],
      [5, 'Forth', '7', '.... . .-.. .-.. ---', 'QUEENS', 'Q . . .'], [6, 'Prolog', '5', '. . . Q . . . .', 'HANOI', 'true.'], [0, 'B8Script', '8', '::::::', null, null]]) {
      await toggles(bank, name); await shows(LINE);
      await page.keyboard.press('Escape'); await until(`the page of ${name}`, s => /number/.test(s) && !s.includes(LINE));
      if (name === 'Smalltalk') { await page.keyboard.press('Space'); await shows('ANIMALS'); }
      await page.keyboard.press(number); await shows(says);
      await page.click('#reset'); await shows(LINE);
      await page.keyboard.press('1'); await until(`${name} with another key`, s => !s.includes(LINE) && /1$/.test(s));
      if (!menu) continue;
      await page.click('#reset'); await shows(LINE);
      const item = await page.evaluate(menu => [...document.querySelectorAll('#prog option')].find(o => o.textContent.startsWith(menu)).value, menu);
      await page.selectOption('#prog', item); await shows(runs);
    }
    for (const [width, height] of [[390, 780], [780, 360]]) {
      const phone = await (await browser.newContext({ viewport: { width, height }, hasTouch: true, isMobile: true })).newPage(); phone.on('pageerror', e => errors.push(e.message));
      await phone.goto(PAGE); await phone.waitForTimeout(1200);
      const text = () => phone.evaluate(() => [...document.querySelectorAll('#screen div')].map(d => d.textContent.trimEnd()).join('\n'));
      const esc = phone.locator('button', { hasText: /^Esc$/ }).locator('visible=true').first();
      if (!(await text()).includes(LINE)) wrong('on a phone there is no line: ' + await text());
      const box = await esc.boundingBox();
      if (!box || box.y < 0 || box.y + box.height > height) wrong(`the button Esc is not to be seen at ${width} by ${height}: ${JSON.stringify(box)}`);
      if (await phone.evaluate(() => [...document.querySelectorAll('#left, #right')].some(e => e.offsetHeight && e.scrollHeight > e.clientHeight))) wrong(`the keys beside the screen do not fit at ${width} by ${height}`);
      await esc.tap(); await phone.waitForTimeout(700);
      if (!(await text()).includes('To leave:')) wrong('on a phone Esc does not bring the page: ' + await text());
      if (process.argv.includes('--shots')) await phone.screenshot({ path: `phone-${width}.png` });
      await phone.close();
    }
    console.log('six ROMs show their page for Esc, a number on it starts a program, another key is the ROM\'s own, the menu works while the line stands there, and a phone has the button Esc');
  };
  if (process.argv.includes('--howto-computers')) { await howtoComputers(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (process.argv.includes('--howto')) { await howto(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }

  await page.goto(PAGE);
  const there = await page.evaluate(() => JSON.parse(document.getElementById('roms').textContent).map(r => r.kind));   // which ROMs the flash has: one that is not there is not tested
  const has = kind => there.includes(kind) || void console.log(`(no ROM bank has ${kind} yet: left out)`);

  // 9
  const testRom = async () => {
    await page.goto(PAGE); await page.evaluate(() => localStorage.clear()); await page.reload(); await page.waitForTimeout(1200);
    await toggles(31, 'Test ROM');
    const good = 'All good\n\nr RAM  m machine';
    await shows(good);
    if (!(await said()).startsWith('The test ROM,')) wrong('the line under the screen is ' + await said());
    const says = ['A9 stuck. U10 pin 26, U8 pin 17', 'A13 stuck. U10 pin 28', 'A6 stuck. U10 pin 6', 'D3 bad. U10 pin 17', '3 No RAM.', '$5A3C holds', 'RRRRRR', 'the FIFOs. U11', null];
    for (const [i, text] of says.entries()) {
      await page.selectOption('#prog', { label: `Fault ${i + 1}` });
      if (text) await shows(text); else { await page.waitForTimeout(5000); if ((await screen()).trim()) wrong('fault 9 shows something: ' + await screen()); }
      if (!(await said()).startsWith(`Fault ${i + 1}: something on this board is broken.`)) wrong('the line under the screen is ' + await said());
    }
    if (await page.textContent('#probe') !== '$07') wrong('with fault 9 a probe reads ' + await page.textContent('#probe'));
    await page.selectOption('#prog', { label: 'Mend it' }); await shows(good);
    await page.selectOption('#prog', { label: 'Fault 9' });
    await toggles(1, 'BASIC'); await shows('OK');                   // (it would show nothing on a board that was still broken)
    await toggles(31, 'Test ROM'); await shows(good);
    console.log('the test ROM passes on the good board, and its nine faults show what they should');
  };
  // 12
  const pascal = async () => {
    await page.goto(PAGE); await page.evaluate(() => localStorage.clear()); await page.reload(); await page.waitForTimeout(1200);
    const command = ms => until('the command line', s => s.startsWith('Command: E(dit, R(un, F(ile, C(omp, L(ink, X(ecute, '), ms);
    const key = async (k, text) => { await page.keyboard.press(k); await shows(text); await page.waitForTimeout(150); };
    await toggles(3, 'UCSD Pascal');
    const start = await command();
    if (!(await said()).includes('for education, research and non-profit use only')) wrong('the terms are not under the screen: ' + await said());
    await key('e', 'No workfile is present'); await page.keyboard.press('Enter'); await shows('>Edit:'); await page.waitForTimeout(150);
    await key('i', '>Insert:'); await page.keyboard.type('PROGRAM MINE;\nBEGIN\nWRITELN(\'SEVEN\', 6 * 9)\nEND.', { delay: 15 });
    await page.keyboard.press('Control+c'); await shows('>Edit:'); await page.waitForTimeout(150);
    for (const k of ['ArrowUp', 'ArrowUp', 'ArrowUp']) { await page.keyboard.press(k); await page.waitForTimeout(150); }
    await key('q', '>Quit:'); await page.keyboard.press('u'); await command();
    await page.keyboard.press('r'); await shows('SEVEN54'); await command();
    await key('f', 'Filer:'); await key('s', 'Save as'); await type('#9:MINE'); await shows('WORK:MINE.CODE'); await page.waitForTimeout(300);
    await page.keyboard.press('q'); await command(); await page.waitForTimeout(1000);
    if (!(await listed()).some(f => f.startsWith('MINE.TEXT'))) wrong('the list by the card has no MINE.TEXT: ' + await listed());
    await page.selectOption('#cardfiles', 'MINE.TEXT');
    let [name, data] = await saved(() => page.click('#cardget'));
    if (name !== 'MINE.PAS' || data.toString() !== "PROGRAM MINE;\nBEGIN\nWRITELN('SEVEN', 6 * 9)\nEND.\n") wrong(`MINE.TEXT came off as ${name}: ${JSON.stringify(data.toString())}`);
    await page.reload(); await page.waitForTimeout(1200);
    await toggles(3, 'UCSD Pascal'); await command();
    await key('x', 'Execute'); await type('#9:MINE'); await shows('SEVEN54'); await command();
    await page.selectOption('#prog', 'pascal/WORDS'); const words = await shows('Words of what text?'); await type('#10:WORDS.TEXT'); await shows('90 different'); await command();
    fs.writeFileSync(path.join(TMP, 'SQUARE.PAS'), 'PROGRAM SQUARE;\r\nVAR I: INTEGER;\r\nBEGIN\r\n  FOR I := 1 TO 9 DO WRITE(I * I, \' \');\r\n  WRITELN\r\nEND.\r\n');
    await page.selectOption('#cardwhere', '9');
    await page.setInputFiles('#cardfile', path.join(TMP, 'SQUARE.PAS'));
    if (!await saidSoon(t => t.startsWith('SQUARE.TEXT is on unit 9. F, G and #9:SQUARE make it your workfile'))) wrong('the .PAS file did not go on: ' + await said());
    await page.waitForTimeout(500); await command();
    await key('f', 'Filer:'); await key('g', 'Throw away current workfile'); await key('y', 'Get'); await type('#9:SQUARE'); await shows('loaded'); await page.waitForTimeout(300); await page.keyboard.press('q'); await command();
    await page.keyboard.press('r'); await shows('1 4 9 16 25 36 49 64 81'); await command(); await page.waitForTimeout(1000);
    [name, data] = await saved(() => page.click('#cardsave'));
    if (name !== 'UNIT9.VOL' || data.length > 40 * 512) wrong(`the image of unit 9 is ${name}, ${data.length} bytes`);
    // a program with reals is linked by itself. Then the page comes with another unit 4: the workfile is still there, and unit 9 as it was
    fs.writeFileSync(path.join(TMP, 'REAL.PAS'), 'PROGRAM REAL1;\nBEGIN\n  WRITELN(SQRT(2):8:4)\nEND.\n');
    await page.setInputFiles('#cardfile', path.join(TMP, 'REAL.PAS')); await saidSoon(t => t.startsWith('REAL.TEXT is on unit 9')); await page.waitForTimeout(500); await command();
    await key('f', 'Filer:'); await key('g', 'Throw away current workfile'); await key('y', 'Get'); await type('#9:REAL'); await shows('loaded'); await page.waitForTimeout(300); await page.keyboard.press('q'); await command();
    await page.keyboard.press('r'); await shows('1.4142'); await command();
    await key('e', '>Edit:'); await page.waitForTimeout(300); await key('q', '>Quit:'); await page.keyboard.press('u'); await command(); await page.waitForTimeout(1000);
    await page.evaluate(() => localStorage.setItem('unit4', '1')); await page.reload(); await page.waitForTimeout(1200);
    if (!(await said()).startsWith("This page has new files on Pascal's unit 4")) wrong('a new unit 4 was not told of: ' + await said());
    await page.selectOption('#cardwhere', '4');
    if (!(await listed()).some(f => f.startsWith('SYSTEM.WRK.TEXT')) || (await listed()).length !== 10) wrong('the workfile did not come over to the new unit 4: ' + await listed());
    await toggles(3, 'UCSD Pascal'); await command(); await page.keyboard.press('r'); await shows('1.4142'); await command();
    await page.selectOption('#cardwhere', '9');
    if (!(await listed()).some(f => f.startsWith('SQUARE.TEXT'))) wrong('unit 9 is not as it was: ' + await listed());
    await page.click('#cardfmt'); await page.click('#cardfmt'); await page.waitForTimeout(300);
    if ((await listed()).length !== 1 || !(await listed())[0].startsWith('WORK: 0 files')) wrong('unit 9 is not empty after Format: ' + await listed());
    await page.setInputFiles('#cardimg', path.join(TMP, 'UNIT9.VOL'));
    if (!await saidSoon(t => t.startsWith('UNIT9.VOL is unit 9 now'))) wrong('the image did not go back: ' + await said());
    if ((await listed()).length !== 4) wrong('unit 9 has not its three files again: ' + await listed());
    await page.selectOption('#cardwhere', '12'); await page.click('#cardfmt'); await page.click('#cardfmt'); await page.waitForTimeout(300);
    if (!(await listed())[0].startsWith('DISK12: 0 files, 2,045K')) wrong('Format made no volume on unit 12: ' + await listed());
    console.log(`the p-System starts ${(start / 1000).toFixed(1)} s after the toggles; a program is written, run, filed, and there again when the page is opened again. WORDS from the menu runs after ${(words / 1000).toFixed(1)} s, `
      + `and a .PAS file goes on, runs, and comes off with unit 9's image`);
  };
  // 15
  const flex = async () => {
    await page.goto(PAGE); await page.evaluate(() => localStorage.clear()); await page.reload(); await page.waitForTimeout(1200);
    const plus = ms => until('+++', s => s.endsWith('+++'), ms);
    const options = () => page.evaluate(() => [...document.querySelectorAll('#prog option')].map(o => o.textContent));
    const pick = async start => page.selectOption('#prog', { label: (await options()).find(t => t.startsWith(start)) || wrong(`the menu has no ${start}: ${await options()}`) });
    await toggles(10, 'FLEX on a 6809');
    const start = await shows('DATE');
    if (!(await said()).startsWith('FLEX 9.1, on a 6809.')) wrong('the line under the screen is ' + await said());
    await type('12,29,26'); await plus();
    await pick('CAT');
    for (let i = 0; i < 8 && !/SECTORS LEFT/.test(await screen()); i++) {   // FLEX waits after each 22 lines, and Esc goes on
      let was; do { was = await screen(); await page.waitForTimeout(700); } while (was !== await screen());
      if (!/SECTORS LEFT/.test(was)) await page.keyboard.press('Escape');
    }
    await until('the whole list', s => /SECTORS LEFT/.test(s) && s.endsWith('+++'));
    await pick('BUILD'); await shows('HELLO FROM FLEX\nON THE VMH11'); await plus(); await page.waitForTimeout(500);
    if (await page.inputValue('#cardwhere') !== 'f1') wrong('the card\'s list is not for drive 1: ' + await page.inputValue('#cardwhere'));
    if (!(await listed()).some(f => f.startsWith('HELLO.TXT'))) wrong('the list by the card has no HELLO.TXT: ' + await listed());
    await page.selectOption('#cardfiles', 'HELLO.TXT');
    let [name, data] = await saved(() => page.click('#cardget'));
    if (name !== 'HELLO.TXT' || data.toString() !== 'HELLO FROM FLEX\nON THE VMH11\n') wrong(`HELLO.TXT came off as ${name}: ${JSON.stringify(data.toString())}`);
    fs.writeFileSync(path.join(TMP, 'NOTE.TXT'), 'A NOTE FROM THE PC\r\n    WITH FOUR SPACES\r\n');
    await page.setInputFiles('#file', path.join(TMP, 'NOTE.TXT'));
    if (!await saidSoon(t => t.startsWith('NOTE.TXT is on drive 1'))) wrong('the .TXT file did not go on: ' + await said());
    await type('LIST 1.NOTE.TXT'); await shows('A NOTE FROM THE PC\n    WITH FOUR SPACES'); await plus();
    [name, data] = await saved(() => page.click('#cardsave'));
    if (name !== 'DRIVE1.DSK' || data.length !== 80 * 72 * 256) wrong(`the image of drive 1 is ${name}, ${data.length} bytes`);
    await page.click('#cardfmt'); await page.click('#cardfmt'); await page.waitForTimeout(300);
    if ((await listed()).length !== 1 || !/: 0 files/.test((await listed())[0])) wrong('drive 1 is not empty after Format: ' + await listed());
    await type('CAT 1'); await plus();
    if (/NOTE +\.TXT/.test((await screen()).split('CAT 1').pop())) wrong('FLEX still lists NOTE.TXT on the new disk:\n' + await screen());
    await page.setInputFiles('#file', path.join(TMP, 'DRIVE1.DSK'));
    if (!await saidSoon(t => t.startsWith("DRIVE1.DSK is the disk on FLEX's drive 1"))) wrong('the .DSK did not go on: ' + await said());
    await type('CAT 1'); await until('the two files again', s => /HELLO +\.TXT/.test(s.split('CAT 1').pop()) && /NOTE +\.TXT/.test(s.split('CAT 1').pop()) && s.endsWith('+++'));
    await page.reload(); await page.waitForTimeout(1200);
    await page.selectOption('#cardwhere', 'f1');
    if (!(await listed()).some(f => f.startsWith('NOTE.TXT'))) wrong('drive 1 is not as it was after the page was opened again: ' + await listed());
    // on a phone
    const phone = await (await browser.newContext({ ...devices['iPhone 13'] })).newPage();
    phone.on('pageerror', e => errors.push(e.message));
    await phone.goto(PAGE); await phone.waitForTimeout(1000);
    await phone.evaluate(() => document.body.classList.add('menu'));
    await toggles(10, 'FLEX on a 6809', phone); await phone.waitForTimeout(3000);
    const r = await phone.evaluate(() => { const b = document.querySelector('#screen').getBoundingClientRect(); return [b.left, b.right, innerWidth, document.documentElement.scrollWidth]; });
    if (r[0] < 0 || r[1] > r[2] || r[3] > r[2]) wrong(`a phone with FLEX: the screen is at ${r[0]} to ${r[1]}, the page ${r[3]} wide, the phone ${r[2]}`);
    await phone.context().close();
    console.log(`FLEX asks for the date ${(start / 1000).toFixed(1)} s after the toggles. CAT and BUILD from the menu, a file off drive 1 and one on, `
      + 'and drive 1\'s image off, formatted, and opened again as a .DSK; and it fits a phone');
  };
  // 16
  const mine = async () => {
    const top = path.join(TMP, 'mine'), at = path.join(top, 'VMH11', 'simulator'), folder = path.join(top, 'VMH11-files');
    fs.mkdirSync(at, { recursive: true }); fs.mkdirSync(folder);
    fs.copyFileSync(path.resolve(__dirname, '..', 'simulator', 'index.html'), path.join(at, 'index.html'));
    const { FlexDisk } = require('../simulator/machine.js');
    const disk = name => { const d = FlexDisk.fresh(80, 72, name); d.add('NOTE.TXT', Uint8Array.from(Buffer.from(`THIS IS ${name}\n`))); return Buffer.from(d.d); };
    const ours = fs.readFileSync(path.resolve(__dirname, '..', 'banks', 'languages', 'basic', 'programs', 'GUESS.BAS'));
    const files = { 'basic/HELLO.BAS': Buffer.from('10 PRINT "HI ";6*7\n'), 'basic/GUESS.BAS': ours, 'ONE.DSK': disk('ONE'), 'flex/TWO.DSK': disk('TWO'), 'flex/README.TXT': Buffer.from('x'), 'chip8/DOT.CH8': Buffer.from('A206D0181204FFFFFFFFFFFFFFFF', 'hex') };
    const write = names => fs.writeFileSync(path.join(folder, 'files.js'), 'window.MY_FILES = ' + JSON.stringify(names.map(n => ({ path: n, data: files[n].toString('base64') }))));
    const open = async () => { await page.goto('file://' + path.join(at, 'index.html')); await page.waitForTimeout(1200); };
    const list = () => page.evaluate(() => [...document.querySelectorAll('#prog optgroup[label="My files"] option')].map(o => o.textContent).join());
    const same = async want => { if (await list() !== want) wrong(`"My files" has ${await list()}, not ${want}`); };
    write(Object.keys(files)); await open(); await page.evaluate(() => localStorage.clear()); await open();
    await same('');
    await toggles(1, 'BASIC'); await same('HELLO.BAS');
    await page.selectOption('#prog', { label: 'HELLO.BAS' }); await shows('HI  42');
    if (there.includes('chip8')) { await toggles(17, 'CHIP-8'); await same('DOT.CH8'); await page.selectOption('#prog', { label: 'DOT.CH8' }); await shows('DOT.CH8 by'); }
    await toggles(10, 'FLEX on a 6809'); await same('ONE.DSK, a disk,TWO.DSK, a disk'); await shows('DATE');
    await page.selectOption('#prog', { label: 'ONE.DSK, a disk' }); if (!await saidSoon(t => t.startsWith("ONE.DSK is the disk on FLEX's drive 1"))) wrong('the disk did not go on: ' + await said());
    await page.selectOption('#cardwhere', 'f2'); await page.selectOption('#prog', { label: 'TWO.DSK, a disk' });
    if (!await saidSoon(t => t.startsWith("TWO.DSK is the disk on FLEX's drive 2"))) wrong('the second disk did not go on: ' + await said());
    const plus = () => until('+++', s => s.endsWith('+++'));
    await type('12,29,26'); await plus(); await type('LIST 1.NOTE'); await shows('THIS IS ONE'); await plus(); await type('LIST 2.NOTE'); await shows('THIS IS TWO'); await plus();
    await type('COPY 1.NOTE.TXT 1.AGAIN.TXT'); await shows('COPY 1.NOTE.TXT 1.AGAIN.TXT');      // (seen first: else the +++ may be the one that it was typed at)
    await plus(); await page.waitForTimeout(1000);
    await open(); await page.selectOption('#cardwhere', 'f1');
    if (!(await listed()).some(f => f.startsWith('AGAIN.TXT'))) wrong('what FLEX wrote on ONE.DSK is not there when the page is opened again: ' + await listed());
    write(['ONE.DSK']); await open();
    if (!(await said()).startsWith('Not in your folder any more: TWO.DSK')) wrong('a disk is gone, and the page says ' + await said());
    await page.selectOption('#cardwhere', 'f2');
    if (!(await listed())[0].startsWith('FREE')) wrong("drive 2 is not the page's again: " + await listed());
    // folders for CP/M's drives: what is in them is on the drive, in that area, and what CP/M writes there stays, whatever the folder gets
    const onE = more => fs.writeFileSync(path.join(folder, 'files.js'), 'window.MY_FILES = ' + JSON.stringify(Object.entries({ 'cpm/E/PACK/HI.SUB': 'DIR\n', 'cpm/E/TWO.TXT': 'two\n', 'cpm/E3/THREE.TXT': 'three\n', 'cpm/LOOSE.COM': 'x', ...more }).map(([path, text]) => ({ path, data: Buffer.from(text).toString('base64') }))));
    const drive = async want => { await page.selectOption('#cardwhere', 'd4'); const got = (await listed()).slice(1).map(f => f.split(' ')[0]).join(); if (got !== want) wrong(`drive E: has ${got}, not ${want}`); };
    onE({}); await open(); await drive('HI.SUB,TWO.TXT,3:THREE.TXT');
    await toggles(9, 'CP/M on a Z80'); await same('LOOSE.COM'); await shows('A>');
    const prompt = letter => until(letter + '>', s => s.endsWith(letter + '>'));
    await type('PIP E:MADE.TXT=E:TWO.TXT'); await shows('MADE.TXT=E:TWO.TXT'); await prompt('A'); await type('ERA E:HI.SUB'); await shows('ERA E:HI.SUB'); await prompt('A');
    await type('E:'); await prompt('E'); await type('USER 3'); await shows('USER 3'); await prompt('E'); await type('TYPE THREE.TXT'); await shows('\nthree'); await prompt('E');
    await type('SAVE 1 X.BIN'); await shows('SAVE 1 X.BIN'); await prompt('E'); await page.waitForTimeout(1200);
    await open(); await drive('MADE.TXT,TWO.TXT,3:THREE.TXT,3:X.BIN');
    onE({ 'cpm/E/A.TXT': 'new\n' }); await open(); await drive('A.TXT,MADE.TXT,TWO.TXT,3:THREE.TXT,3:X.BIN');
    await page.click('#cardfmt'); await page.click('#cardfmt'); await page.waitForTimeout(700); await drive('A.TXT,HI.SUB,TWO.TXT,3:THREE.TXT');
    console.log("a person's own files: each ROM lists its own, a BASIC program runs, two disks go on FLEX's drives, and what is written on them is kept. Folders E and E3 in cpm are drive E: and its area 3, and there too");
  };
  // 23. The PDP-8, with the page's OS/8 and with a disk of a person's own
  const os8 = async () => {
    const top = path.join(TMP, 'os8'), at = path.join(top, 'VMH11', 'simulator'), folder = path.join(top, 'VMH11-files'), P = p => p.selectOption('#cardwhere', 'e0');
    fs.mkdirSync(at, { recursive: true }); fs.mkdirSync(folder);
    fs.copyFileSync(path.resolve(__dirname, '..', 'simulator', 'index.html'), path.join(at, 'index.html'));
    const write = files => fs.writeFileSync(path.join(folder, 'files.js'), 'window.MY_FILES = ' + JSON.stringify(Object.entries(files).map(([path, data]) => ({ path, data: data.toString('base64') }))));
    const open = async () => { await page.goto('file://' + path.join(at, 'index.html')); await page.waitForTimeout(1200); await toggles(13, 'OS/8 on a PDP-8'); };
    const dot = ms => until("OS/8's dot", s => /(^|\n)\.$/.test(s), ms), kept = () => page.waitForTimeout(1500);      // (the card is kept a second after the last write)
    write({}); await open(); await page.evaluate(() => localStorage.clear()); await open();
    const start = await dot();
    if (!/A PDP-8 with 32K words.*non-commercial/s.test(await said())) wrong('the page says ' + await said());
    await page.selectOption('#prog', { label: 'EXE HELLO.FT — FORTRAN IV: compile it, link it, run it' });
    await shows('HELLO FROM FORTRAN'); await shows('5   2.23607'); await dot();
    await page.selectOption('#prog', { label: 'R BASIC — a program with square roots' }); await shows('HELLO FROM BASIC'); await shows('2.23607 \n'.trimEnd());
    await until('READY', s => s.endsWith('READY') || /READY\n*$/.test(s)); await type('BYE'); await dot();
    await page.keyboard.type('copy mine.bx'); await page.keyboard.press('Backspace'); await type('a<hello.ba'); await dot();
    await type('type mine.ba'); await shows('TYPE MINE.BA'); await shows('10 REM'); await dot();
    // picked while BASIC runs: OS/8 is started again
    await type('r basic'); await shows('NEW OR OLD'); await page.selectOption('#prog', { label: 'DIR — the files on DSK:' }); await shows('MINE  .BA'); await dot();
    await kept(); await open(); await dot(); await type('dir mine.*'); await shows('MINE  .BA   1'); await dot();
    await P(page); const [name, image] = await saved(() => page.click('#cardsave'));
    if (name !== 'OS8-0.RK05' || image.length > 6496 * 512) wrong(`the image of drive 0 is ${name}, ${image.length} bytes`);
    const mine = path.join(TMP, 'OWN.RK05'), bad = path.join(TMP, 'BAD.RK05'); fs.writeFileSync(mine, image); fs.writeFileSync(bad, Buffer.alloc(6496 * 512 + 1));
    await page.selectOption('#cardwhere', 'e1');
    await page.setInputFiles('#file', bad); if (!await saidSoon(t => t.startsWith('BAD.RK05 is no disk for a PDP-8: it has 3,325,953 bytes'))) wrong('a disk that is too big: ' + await said());
    await page.setInputFiles('#file', mine); if (!await saidSoon(t => t.startsWith("OWN.RK05 is the disk on the PDP-8's drive 1"))) wrong('an image is opened: ' + await said());
    await type('dir rkb1:mine.*'); await shows('DIR RKB1:MINE.*'); await until('MINE.BA on drive 1', s => /RKB1:MINE\.\*[^]*MINE  \.BA   1/.test(s)); await dot();
    await P(page); await page.click('#cardfmt'); await page.click('#cardfmt');
    if (!await saidSoon(t => t.startsWith("The PDP-8's drive 0 is as it was at the start: OS/8."))) wrong('Format says ' + await said());
    await dot(); await type('dir'); await shows('FREE BLOCKS'); if (/MINE/.test(await screen())) wrong('Format left MINE.BA');
    // a disk in the folder, packed
    await page.selectOption('#cardwhere', 'Z'); if (!(await listed()).some(f => f.startsWith('ZORK1'))) wrong('the list of our own files is ' + await listed());
    await page.evaluate(() => localStorage.clear()); write({ 'os8/own.rk05.gz': zlib.gzipSync(image) }); await open(); await dot(); await type('dir mine.*'); await shows('MINE  .BA   1');
    await P(page); if (!/own\.rk05\.gz/.test((await listed())[0])) wrong('drive 0 has ' + await listed());
    write({}); await open(); await dot(); await type('dir mine.*'); await shows('FREE BLOCKS'); if (/MINE  \.BA/.test(await screen())) wrong("the folder's disk is gone, and is still on drive 0");
    await page.evaluate(() => localStorage.clear());
    const phone = await (await browser.newContext({ ...devices['iPhone 13'] })).newPage();
    phone.on('pageerror', e => errors.push(e.message));
    await phone.goto(PAGE); await phone.waitForTimeout(1000); await phone.evaluate(() => document.body.classList.add('menu'));
    await toggles(13, 'OS/8 on a PDP-8', phone); await phone.waitForTimeout(500);
    const r = await phone.evaluate(() => { const b = document.querySelector('#screen').getBoundingClientRect(); return [b.left, b.right, innerWidth, document.documentElement.scrollWidth]; });
    if (r[0] < 0 || r[1] > r[2] || r[3] > r[2]) wrong(`a phone with the PDP-8: the screen is at ${r[0]} to ${r[1]}, the page ${r[3]} wide, the phone ${r[2]}`);
    await phone.context().close();
    console.log(`the PDP-8: OS/8's dot ${(start / 1000).toFixed(1)} s after the page is there; FORTRAN and BASIC from the list; what is written is kept; images and a disk of one's own go on and off`);
  };
  // 24. The 1802. Elf/OS comes to its prompt from the page's disk. The list runs BASIC; a program is saved, and is there when the page is opened again;
  // the disk's image is saved, and is opened again after Format. And a phone
  const elf = async () => {
    const open = async () => { await page.goto(PAGE); await page.waitForTimeout(1200); await toggles(8, 'COSMAC ELF'); await menu2(); };
    const menu2 = async () => { await shows('RESET comes back here'); await page.waitForTimeout(200); await page.keyboard.press('2'); };
    const prompt = ms => until("Elf/OS's prompt", s => /(^|\n): ?$/.test(s), ms), kept = () => page.waitForTimeout(1500);      // (the card is kept a second after the last write)
    await open(); await page.evaluate(() => localStorage.clear()); await open();
    const start = await prompt();
    if (!/An RCA 1802.*commercial/s.test(await said())) wrong('the page says ' + await said());
    await page.selectOption('#prog', { label: "basic — Mike Riley's Rc/Basic" }); await shows('RC/Basic L2');
    await type('10 for i=1 to 3'); await type('20 print i*i*i'); await type('30 next i'); await type('run'); await shows('27');
    await type('save "cubes"'); await type('bye'); await prompt();
    // picked while BASIC runs: Elf/OS is started again
    await type('basic'); await shows('RC/Basic L2'); await page.selectOption('#prog', { label: 'dir — the folders on the disk' }); await shows('cubes'); await prompt();
    await kept(); await open(); await prompt(); await type('dir'); await shows('cubes'); await prompt();
    await page.selectOption('#cardwhere', 'l0'); const [name, image] = await saved(() => page.click('#cardsave'));
    if (name !== 'ELFOS.IMG' || image.length > 65536 * 512) wrong(`the image of the disk is ${name}, ${image.length} bytes`);
    await page.click('#cardfmt'); await page.click('#cardfmt');
    if (!await saidSoon(t => t.startsWith("Elf/OS's disk is as it was at the start: Elf/OS."))) wrong('Format says ' + await said());
    await menu2(); await prompt(); await type('dir'); await shows('asm/'); await prompt(); if (/cubes/.test(await screen())) wrong('Format left cubes');
    const mine = path.join(TMP, 'OWN.IMG'); fs.writeFileSync(mine, image);
    await page.setInputFiles('#file', mine); if (!await saidSoon(t => t.startsWith("OWN.IMG is Elf/OS's disk."))) wrong('an image is opened: ' + await said());
    await menu2(); await prompt(); await type('dir'); await shows('cubes');
    await page.evaluate(() => localStorage.clear());
    console.log(`the 1802: Elf/OS's prompt ${(start / 1000).toFixed(1)} s after the page is there; BASIC from the list; what is written is kept; the disk is saved as an image, formatted, and opened again`);
  };
  // 24b. The 1802 without Elf/OS: the ELF's keys and our programs, the Studio II's games, and both on a phone
  const elfGames = async () => {
    await page.goto(PAGE); await page.waitForTimeout(1200); await toggles(8, 'COSMAC ELF');
    const begun = () => until('the card\'s list', s => /RESET comes back|STOP|Looking on|A key from/.test(s), 5000), pick = async label => { await page.selectOption('#prog', { label }); await begun(); };     // (so what is seen after it is new)
    // The picture as it is drawn: 32 rows of 64, # where a dot is lit
    const picture = (p = page) => p.evaluate(() => {
      const c = document.getElementById('blocks'), all = c.getContext('2d').getImageData(0, 0, c.width, c.height).data, wide = c.width / 80, high = c.height / 48;
      return Array.from({ length: 32 }, (_, y) => Array.from({ length: 64 }, (_, x) => all[4 * (Math.floor((y + 2.5) * high) * c.width + Math.floor((x + 0.5) * wide)) + 3] > 100 ? '#' : '.').join(''));
    });
    const seen = async (what, test, ms = 15000) => { for (const from = Date.now(); Date.now() - from < ms;) { if (test(await picture())) return; await page.waitForTimeout(100); } wrong(`the picture never showed ${what}:\n${(await picture()).join('\n')}`); };
    const any = rows => rows.join('').includes('#');
    const bits = file => { const d = fs.readFileSync(path.resolve(__dirname, '..', 'banks/computers/elf/software/elf', file)); return at => Array.from({ length: 32 }, (_, y) => [...d.subarray(at + 8 * y, at + 8 * y + 8)].map(v => v.toString(2).padStart(8, '0')).join('').replace(/0/g, '.').replace(/1/g, '#')); };
    // the ELF: every program of ours starts from the list, and one is typed in by hand
    const jupiter = bits('JUPITER.ELF')(256), ship = bits('SHIP.ELF')(0);
    for (const [name, sees] of [['Jupiter', rows => rows.join() === jupiter.join()], ['Ship', rows => rows.slice(0, 20).join() === ship.slice(0, 20).join() && any(rows.slice(20, 27))], ['Count'], ['Add'], ['Catch'], ['Blink']]) {
      const label = await page.evaluate(n => [...document.querySelectorAll('#prog option')].find(o => o.text.startsWith(n + ' ')).text, name);
      await pick(label); await until(name, s => /RUN/.test(s), 15000); if (sees) await seen(name, sees);
    }
    await page.keyboard.press('s'); await page.keyboard.press('l'); await shows('LOAD');
    for (const c of ['F', 'F', 'Enter']) { await page.keyboard.press(c); await page.waitForTimeout(60); }
    await until('a byte typed in', s => /Address 0001 +0000: FF/.test(s), 5000);
    // the Studio II: each game starts from the list. A key is down as long as it is held, and the arrows are on both pads
    const games = await page.evaluate(() => [...document.querySelectorAll('#prog optgroup')].find(g => /Studio II/.test(g.label)).children.length);
    for (let i = 0; i < games; i++) {
      const label = await page.evaluate(i => [...document.querySelectorAll('#prog optgroup')].find(g => /Studio II/.test(g.label)).children[i].text, i);
      await pick(label); await until(label, s => /STUDIO II/.test(s) && !/A key from/.test(s), 15000); await page.waitForTimeout(300); await page.keyboard.down('5'); await page.waitForTimeout(300); await page.keyboard.up('5');     // (Robot Rooms is black until then)
      await seen(label, any);
    }
    await pick('Invaders'); await until('Invaders', s => /STUDIO II/.test(s) && !/A key from/.test(s), 15000); await seen('Invaders', any);
    const gun = async () => (await picture())[31].indexOf('#');     // (it is in the last row)
    const goes = async (key, far) => {                              // (a bomb may hit it: then the game stands still for 2.5 seconds)
      const from = await gun(); let now = from; await page.keyboard.down(key);
      for (let i = 0; i < 60 && !far(now - from); i++) { await page.waitForTimeout(100); now = await gun(); }
      await page.keyboard.up(key); if (!far(now - from)) wrong(`${key}: the gun went from ${from} to ${now}`);
    };
    await goes('ArrowRight', d => d >= 4); await goes('ArrowLeft', d => d <= -2); await page.waitForTimeout(150);
    const still = await gun(); await page.waitForTimeout(400); if (await gun() !== still) wrong(`the gun goes on by itself, from ${still} to ${await gun()}`);
    // a game and a program from the PC
    const st2 = path.join(TMP, 'MINE.ST2'); fs.copyFileSync(path.resolve(__dirname, '..', 'banks/computers/elf/software/studio2/BUCKETS.ST2'), st2);
    await page.setInputFiles('#file', st2); await begun(); await until('MINE.ST2', s => /STUDIO II   MINE/.test(s), 15000); await seen('MINE.ST2', any);
    const phone = await (await browser.newContext({ ...devices['iPhone 13'] })).newPage();
    phone.on('pageerror', e => errors.push(e.message));
    await phone.goto(PAGE); await phone.waitForTimeout(1000); await phone.evaluate(() => document.body.classList.add('menu'));
    await toggles(8, 'COSMAC ELF', phone); await phone.waitForTimeout(500);
    const r = await phone.evaluate(() => { const b = document.querySelector('#screen').getBoundingClientRect(); return [b.left, b.right, innerWidth, document.documentElement.scrollWidth]; });
    if (r[0] < 0 || r[1] > r[2] || r[3] > r[2]) wrong(`a phone with the 1802: the screen is at ${r[0]} to ${r[1]}, the page ${r[3]} wide, the phone ${r[2]}`);
    for (const [what, label] of [['elf', 'Jupiter — a picture'], ['studio', 'Dot Eater']]) {
      await phone.selectOption('#prog', { label }); await phone.evaluate(() => document.body.classList.remove('menu')); await phone.waitForTimeout(4500);
      const wide = await phone.evaluate(() => [document.documentElement.scrollWidth, innerWidth, document.querySelectorAll('#touch button').length]);
      if (wide[0] > wide[1] || wide[2] < 15) wrong(`a phone with ${what}: the page is ${wide[0]} wide, the phone ${wide[1]}, and there are ${wide[2]} keys`);
      if (!any(await picture(phone))) wrong(`a phone with ${what}: there is no picture`);
      if (process.env.SHOTS) await phone.screenshot({ path: path.join(process.env.SHOTS, `phone-${what}.png`) });
    }
    await phone.context().close();
    console.log(`the 1802: six programs for the ELF and ${games} games for the Studio II start from the list; a key is down as long as it is held; a game from the PC; and a phone`);
  };
  // 20. The PDP-11, with no disk, with a small one of our own, and with MINI-UNIX if it is there
  const unix = async () => {
    const top = path.join(TMP, 'unix'), at = path.join(top, 'VMH11', 'simulator'), folder = path.join(top, 'VMH11-files'), home = path.resolve(__dirname, '..', 'banks', 'computers', 'pdp11');
    fs.mkdirSync(at, { recursive: true }); fs.mkdirSync(folder);
    fs.copyFileSync(path.resolve(__dirname, '..', 'simulator', 'index.html'), path.join(at, 'index.html'));
    const hello = execFileSync('python3', ['-c', 'import sys, asm11; sys.stdout.buffer.write(asm11.assemble(open(sys.argv[1]).read()))', path.join(home, 'programs', 'hello.s')], { cwd: __dirname });
    const write = files => fs.writeFileSync(path.join(folder, 'files.js'), 'window.MY_FILES = ' + JSON.stringify(Object.entries(files).map(([path, data]) => ({ path, data: data.toString('base64') }))));
    const open = async () => { await page.goto('file://' + path.join(at, 'index.html')); await page.waitForTimeout(1200); await toggles(14, 'PDP-11/40'); };
    const kept = () => page.evaluate(() => new Promise(r => setTimeout(() => r(Object.keys(JSON.parse(localStorage.getItem('card3') || '[]')).length), 1500)));    // (a second after the last write)
    write({}); await open(); await page.evaluate(() => localStorage.clear()); await open();
    await shows('No disk on drive 0');
    // the text under the list: More shows all of it, over the terminal, and nothing else moves whatever it says
    const where = () => page.evaluate(() => ['screen', 'reset', 'cardadd'].map(id => { const r = document.getElementById(id).getBoundingClientRect(); return [r.left, r.top, r.width, r.height].join(); }).join(' '));
    const size = page.viewportSize(); await page.setViewportSize({ width: 620, height: 900 }); await page.waitForTimeout(300); if (await page.isVisible('#hide')) await page.click('#hide');
    const before = await where(); await page.click('#more');
    if (!await page.evaluate(() => { const s = document.getElementById('say'); return s.scrollHeight <= s.clientHeight + 1; })) wrong('More does not show all of the text');
    await page.selectOption('#prog', { index: 2 });
    if (await page.evaluate(() => document.getElementById('about').classList.contains('all')) || await where() !== before) wrong('the page moved with its text: ' + before + ', and now ' + await where());
    await page.setViewportSize(size); await open();
    await shows('3. At the @ type rkmx');
    const link = await page.evaluate(() => [...document.querySelectorAll('#screen a')].map(a => a.href).join());
    if (link !== 'https://www.tuhs.org/Archive/Distributions/USDL/Mini-Unix/tape1.bin.gz') wrong('the address on the terminal links to ' + link);
    if (!/no disk to start from.*tape1\.bin\.gz.*VMH11-files.unix/s.test(await said())) wrong('without a disk the page says ' + await said());
    await page.selectOption('#prog', { label: 'Start Unix, and log in' });
    if (!/no disk to start from/.test(await said())) wrong('Unix is picked and there is no disk, and the page says ' + await said());

    // our own small disk, packed. It goes to drive 0 by itself, and so does the next one to drive 1. A note there is no disk
    write({ 'unix/b.bin': hello, 'unix/a.bin.gz': zlib.gzipSync(hello), 'unix/README.TXT': Buffer.from('x'), 'unix/NOTES.TXT': Buffer.from('x') }); await open();
    const mineHas = await page.evaluate(() => [...document.querySelectorAll('#prog optgroup[label="My files"] option')].map(o => o.textContent).join());
    if (mineHas !== 'a.bin.gz, a disk,b.bin, a disk') wrong('"My files" has ' + mineHas);
    await shows('A PDP-11 on eleven chips\n\nHALT 000032', 8000);
    for (const d of [0, 1]) {
      await page.selectOption('#cardwhere', 'r' + d);
      const [name, data] = await saved(() => page.click('#cardsave'));
      if (name !== `DRIVE${d}.RK` || !data.subarray(0, hello.length).equals(hello) || data.subarray(hello.length).some(x => x)) wrong(`the image of drive ${d} is not the disk: ${name}, ${data.length} bytes`);
    }
    const put = path.join(TMP, 'MINE.RK'), bad = path.join(TMP, 'BAD.RK');
    fs.writeFileSync(put, Buffer.concat([hello, Buffer.alloc(4872 * 512 - hello.length, 5)])); fs.writeFileSync(bad, Buffer.alloc(4872 * 512 + 1));
    await page.selectOption('#cardwhere', 'r3');
    await page.setInputFiles('#file', bad); if (!await saidSoon(t => t.startsWith('BAD.RK is no disk for a PDP-11: it has 2,494,465 bytes'))) wrong('a disk that is too big: ' + await said());
    await page.setInputFiles('#file', put); if (!await saidSoon(t => t.startsWith("MINE.RK is the disk on the PDP-11's drive 3"))) wrong('an image is opened: ' + await said());
    await kept(); await open(); await page.selectOption('#cardwhere', 'r3');
    const [, again] = await saved(() => page.click('#cardsave'));
    if (!again.equals(fs.readFileSync(put))) wrong('the image that was opened is not on drive 3 when the page is opened again');
    // a disk goes from the folder, and another is on drive 0 now
    write({ 'unix/b.bin': Buffer.concat([hello, Buffer.from('more')]) }); await open();
    if (!(await listed())[0] || !/b\.bin/.test(await (await page.selectOption('#cardwhere', 'r0'), page.textContent('#cardfiles')))) wrong('b.bin is not on drive 0');
    await page.evaluate(() => localStorage.clear());

    const tape = path.join(process.env.MINIUNIX || path.join(home, 'ext'), 'tape1.bin');
    let how = 'MINI-UNIX is not there, and was left out';
    if (fs.existsSync(tape)) {
      write({ 'unix/tape1.bin': fs.readFileSync(tape) }); await open();
      const ready = ms => until("Unix's prompt", s => /(^|\n)#$/.test(s), ms);
      const pick = async (label, mark, ms) => { await page.selectOption('#prog', { label }); await shows(mark, ms); await ready(ms); };
      await page.waitForTimeout(500); await page.selectOption('#prog', { label: 'Start Unix, and log in' });
      const start = await ready(60000);
      await pick('A program in C: hello, world', '# a.out\nhello, world', 150000);
      await type('who >we; sync'); await page.waitForTimeout(500); await ready(); const sectors = await kept();
      if (!sectors) wrong('what Unix wrote is not kept');
      await type('cat'); await page.waitForTimeout(3000);              // a program that waits for its input: the page must not type into it. (Sooner, Unix ignores Delete)
      await page.selectOption('#prog', { label: 'dc — 2 to the 200th' }); if (!(await said()).startsWith('Unix is not at its prompt')) wrong('cat runs, and the page says ' + await said());
      await page.click('[data-ctl="3"]'); await ready();               // Stop is Delete here
      await open(); await page.selectOption('#prog', { label: 'Start Unix, and log in' }); await ready(60000);
      await type('cat we hello.c'); await shows('main()'); await shows('root    tty8');
      await page.selectOption('#cardwhere', 'r0'); await page.click('#cardfmt'); await page.click('#cardfmt');
      if (!await saidSoon(t => t.startsWith("The PDP-11's drive 0 is as it is in your folder: tape1.bin"))) wrong('Format says ' + await said());
      const [, whole] = await saved(() => page.click('#cardsave'));
      const own = fs.readFileSync(tape); if (!whole.subarray(0, own.length).equals(own)) wrong('Format did not give the disk back as it is in the folder');
      how = `MINI-UNIX logs in from the menu ${(start / 1000).toFixed(0)} s after it is picked, compiles hello.c, and the ${sectors} sectors that it wrote are there when the page is opened again`;
    }
    // on a phone
    const phone = await (await browser.newContext({ ...devices['iPhone 13'] })).newPage();
    phone.on('pageerror', e => errors.push(e.message));
    await phone.goto(PAGE); await phone.waitForTimeout(1000); await phone.evaluate(() => document.body.classList.add('menu'));
    await toggles(14, 'PDP-11/40', phone); await phone.waitForTimeout(500);
    const r = await phone.evaluate(() => { const b = document.querySelector('#screen').getBoundingClientRect(); return [b.left, b.right, innerWidth, document.documentElement.scrollWidth]; });
    if (r[0] < 0 || r[1] > r[2] || r[3] > r[2]) wrong(`a phone with the PDP-11: the screen is at ${r[0]} to ${r[1]}, the page ${r[3]} wide, the phone ${r[2]}`);
    await phone.context().close();
    console.log('the PDP-11: without a disk it says what is missing; disks from the folder go on its drives, an image off and on again. ' + how);
  };
  // 17. BASIC: the +1 toggle chooses it, and it says so. A program from its menu runs, a decimal is typed, and a game of 1978 starts
  const basic = async () => {
    await page.goto(PAGE); await page.evaluate(() => localStorage.clear()); await page.reload(); await page.waitForTimeout(1200);
    await toggles(1, 'BASIC'); await shows('VMH11 BASIC');
    const options = () => page.evaluate(() => [...document.querySelectorAll('#prog option')].map(o => o.textContent)), pick = async name => page.selectOption('#prog', { label: (await options()).find(t => t.startsWith(name)) });
    await pick('TEMPS'); await shows('-17.7778'); await shows('WHICH IS 212 F.');
    await type('PRINT 10/4'); await shows('2.5');
    await pick('HAMURABI'); await shows('HOW MANY ACRES DO YOU WISH TO BUY?');
    console.log('BASIC: its toggle, TEMPS and HAMURABI from its menu, and 10/4 is 2.5');
  };
  // 22
  const forth = async () => {
    const options = (p = page) => p.evaluate(() => [...document.querySelectorAll('#prog option')].map(o => o.textContent));
    const pick = async (name, p = page) => p.selectOption('#prog', { label: (await options(p)).find(t => t.startsWith(name + ' ')) });
    const prompt = () => until('Forth to say ok', s => s.endsWith(' ok'));
    await page.goto(PAGE); await page.evaluate(() => localStorage.clear()); await page.reload(); await page.waitForTimeout(1200);
    await toggles(5, 'Forth'); await shows('VMH11 Forth');
    if ((await options()).length !== 14) wrong('the menu has not the thirteen programs: ' + await options());
    if ((await listed()).filter(f => /\.FTH/.test(f)).length !== 19) wrong('the card has not the 19 files: ' + await listed());
    await type(': SQUARED DUP * ;'); await prompt(); await type('12 squared .'); await shows('144  ok');
    await page.click('#reset'); await page.waitForTimeout(500); await type('9 SQUARED .'); await shows('81  ok');
    await pick('TT'); await shows('Press any key'); await page.keyboard.press('x'); await page.waitForTimeout(400);
    // the first brick, sent to the wall on the left and dropped: the lowest line of the pit begins with it
    for (let i = 0; i < 5; i++) await page.keyboard.press('j');
    await page.keyboard.press(' ');
    await until('a brick at the left wall', s => { const low = s.split('\n').slice(18, 20); return low.some(line => /^\|\|\s{0,2}[^ |]/.test(line)); }, 10000);
    await page.keyboard.press('q'); await shows('Again?'); await page.keyboard.press('n'); await prompt();
    await pick('LIFE'); await shows('3 generations'); await page.keyboard.press('x'); await prompt();
    await pick('EDIT'); await shows('Block 1'); await page.keyboard.press('Enter'); await page.keyboard.type(': HI ." from a block" ; HI'); await shows('from a block');
    await page.keyboard.press('ArrowUp'); await page.waitForTimeout(100); await page.keyboard.press('Enter'); await page.keyboard.press('ArrowRight'); await page.waitForTimeout(100); await page.keyboard.press('ArrowLeft'); await page.waitForTimeout(100);
    await page.keyboard.press('Escape'); await prompt(); await type('1 LOAD'); await shows('1 LOAD from a block');
    if (!(await listed()).some(f => f.startsWith('BLOCKS.FB'))) wrong('the card has no BLOCKS.FB: ' + await listed());
    await page.waitForTimeout(1000); await page.reload(); await page.waitForTimeout(1200);
    if (await page.textContent('#bank') !== 'ROM bank 5: Forth') await toggles(5, 'Forth');
    await shows('VMH11 Forth'); await type('1 LOAD'); await shows('1 LOAD from a block');
    fs.writeFileSync(path.join(TMP, 'from-a-pc.fs'), ': CUBE DUP DUP * * ;\n7 CUBE .\n');
    await page.setInputFiles('#file', path.join(TMP, 'from-a-pc.fs')); await shows('INCLUDE FROM-A-P.FS 343');
    await type('3 CUBE NIX'); await shows('NIX');
    if (process.env.SHOTS) { await pick('TT'); await shows('Press any key'); await page.keyboard.press('x'); await page.waitForTimeout(3000); await page.screenshot({ path: path.join(process.env.SHOTS, 'forth.png') }); }
    const phone = await (await browser.newContext({ ...devices['iPhone 13'] })).newPage();
    phone.on('pageerror', e => errors.push(e.message));
    await phone.goto(PAGE); await phone.waitForTimeout(800); await phone.evaluate(() => document.body.classList.add('menu')); await toggles(5, 'Forth', phone); await phone.waitForTimeout(700);
    await pick('TT', phone); await phone.evaluate(() => document.body.classList.remove('menu')); await phone.waitForTimeout(8000);
    const fits = await phone.evaluate(() => { const b = document.querySelector('#screen').getBoundingClientRect(); return b.left >= -1 && b.right <= innerWidth + 1 && document.documentElement.scrollWidth <= innerWidth + 1; });
    if (!fits) wrong('Forth on a phone: the screen is wider than the phone');
    const buttons = await phone.evaluate(() => [...document.querySelectorAll('button')].filter(b => b.offsetWidth && /^(j|k|l|Space)$/i.test(b.textContent)).map(b => b.textContent).join());
    if (!/j/i.test(buttons) || !/Space/.test(buttons)) wrong('Tetris on a phone has no buttons to play with: ' + buttons);
    if (process.env.SHOTS) await phone.screenshot({ path: path.join(process.env.SHOTS, 'forth-phone.png') });
    await phone.context().close();              // (or it goes on running, and what comes next has half the PC)
    console.log('Forth: the menu and the card\'s files, a word kept through Reset, Tetris, Life and the block editor, a block kept with the page, a file from the PC, and a phone');
  };
  // 19. The KIM-1, with the panel and without: keys clicked and typed, the list, BASIC, a tape of one's own, and a phone
  const kim1 = async () => {
    const LOOK = { 63: '0', 6: '1', 91: '2', 79: '3', 102: '4', 109: '5', 125: '6', 7: '7', 127: '8', 111: '9', 119: 'A', 124: 'b', 57: 'C', 94: 'd', 121: 'E', 113: 'F', 0: ' ' };
    const digits = async (p = page) => (await p.evaluate(() => { const s = [...document.querySelectorAll('#digits .seg')]; return Array.from({ length: 8 }, (_, d) => s.slice(8 * d, 8 * d + 8).reduce((n, e, i) => n | e.classList.contains('on') << i, 0)); }))
      .map(b => LOOK[b] || '?').join('');
    const show = async (what, test, ms = 15000, p = page) => { for (const end = Date.now() + ms; Date.now() < end; await p.waitForTimeout(50)) if (test(await digits(p))) return digits(p); wrong(`the digits never showed ${what}: ${await digits(p)}`); };
    const click = async (...keys) => { for (const n of keys) await page.click(`#caps [data-key="${n}"]`, { delay: 60 }); await page.waitForTimeout(200 * keys.length); };
    const pick = label => page.selectOption('#prog', { label });
    const over = () => page.evaluate(() => document.body.classList.contains('front'));
    const AD = 16, DA = 17, PLUS = 18, GO = 19, ST = 21, SST = 22;
    await six('2'); await page.waitForTimeout(600);
    if (!await over()) wrong('there is no panel');
    await click(AD, 0, 3, 0, 0, DA, 14, 6, PLUS, 15, 9, AD, 0, 3, 0, 0); await show('what was clicked in', d => d === '0300E6  ');
    await page.keyboard.type('+'); await show('the next byte', d => d === '0301F9  ');
    await pick('A first program: it counts');
    await show('its last byte', d => d === '020702  '); await show('the count', d => /^0200/.test(d) && d !== '0200E6  ');
    await page.waitForTimeout(500); const one = await digits(); await page.waitForTimeout(80); if (one === await digits()) wrong('it does not count: ' + one);
    await click(ST); let at = await show('where it stopped', d => /^020[0-7]/.test(d));
    await click(SST); await show('that SST is on', d => d.slice(6) === '55');
    await click(GO); await show('one step on', d => /^020[025]/.test(d) && d.slice(0, 4) !== at.slice(0, 4));
    await click(SST); await show('that SST is off', d => d.slice(6) === '  ');
    // paste a program as hex: DEC INH for INC
    await page.keyboard.type('n0200v'); await page.waitForTimeout(1000);
    await page.evaluate(() => { const t = new DataTransfer(); t.setData('text', 'C6 F9 20\n'); document.dispatchEvent(new ClipboardEvent('paste', { clipboardData: t, bubbles: true })); });
    await show('what was pasted', d => d === '020220  '); await page.keyboard.type('-'); await show('the address before', d => d === '0201F9  ');

    await pick('Lunar Lander'); await show('the height', d => /^4[3-5]\d\d\d\d  $/.test(d), 20000);
    await page.keyboard.down('9'); await page.waitForTimeout(150); await page.keyboard.up('9');
    await click(15); await show('the fuel', d => /^F?\d+/.test(d) && !/^4[3-5]/.test(d));
    await page.click('#caps [aria-label^="Reset"]'); await shows('RESET comes back here.');

    await pick('Microsoft BASIC, on the terminal'); await until('the first question', s => s.endsWith('MEMORY SIZE?'), 25000);
    await page.waitForTimeout(500); if (await over()) wrong('BASIC talks to the terminal, and the page still shows the panel');
    await type(''); await shows('TERMINAL WIDTH?'); await type(''); await shows('ATN?'); await type('Y'); await shows('48832 BYTES FREE');
    await type('10 PRINT 6*7'); await type('SAVE 20'); await until('the monitor, after SAVE', s => /\n0000 4C$/.test(s)); await page.keyboard.type('G'); await page.waitForTimeout(300); await type('NEW');
    await page.waitForTimeout(300);          // (any key stops this BASIC, NEW too)
    await type('LOAD 20'); await until('the monitor, after LOAD', s => /\n0000 4C$/.test(s) && s.includes('LOAD 20')); await page.keyboard.type('G'); await shows('LOADED'); await type('RUN'); await until('42', s => /\n 42\n/.test(s));
    if (await page.inputValue('#cardwhere') !== 'PTP') wrong('the list by the card is not of the tapes'); if (!(await listed()).some(f => f.startsWith('20.PTP'))) wrong('the card has no 20.PTP: ' + await listed());

    const tape = path.join(TMP, 'mine.ptp'); fs.writeFileSync(tape, ';030400A977110138\r\n;0000010001\r\n');   // three bytes at 0400
    await page.setInputFiles('#file', tape); if (!await saidSoon(t => t.startsWith('10MINE.PTP is on the card, as number 10.'))) wrong('the tape: ' + await said());
    await page.click('#reset'); await six('2'); await page.click('#view'); await page.waitForTimeout(600);
    await page.keyboard.type('n17F9v10n1873g', { delay: 30 }); await show('that it was loaded', d => d.startsWith('0000'));
    await page.keyboard.type('n0400'); await show('its first byte', d => d === '0400A9  ');

    await page.click('#plug'); await shows('Tab  teletype'); if (await over()) wrong('the panel is unplugged, and still there');
    await pick('Bandit');
    await until('25 dollars on the terminal', s => { const l = s.split('\n'); return l.length > 3 && l[1].trimEnd().endsWith('_') && l[2].trimEnd().endsWith('_| |_') && l[3].trimEnd().endsWith('|_   _|'); }, 25000);
    await page.click('#plug'); await page.waitForTimeout(600); if (!await over()) wrong('the panel is plugged in, and not there');

    const phone = await (await browser.newContext({ ...devices['iPhone 13'] })).newPage();
    phone.on('pageerror', e => errors.push(e.message));
    await phone.goto(PAGE); await phone.waitForTimeout(500); await phone.evaluate(() => document.body.classList.add('menu')); await toggles(11, 'Apple 1, KIM-1, PET, CP/M-65', phone); await phone.evaluate(() => document.body.classList.remove('menu'));
    await phone.waitForTimeout(600); await phone.locator('#touch button:visible', { hasText: '2' }).tap();
    await phone.waitForTimeout(600);
    for (const n of [AD, 1, 12, 0, 0]) await phone.tap(`#caps [data-key="${n}"]`);
    await show('1C00 on a phone', d => d.startsWith('1C00'), 5000, phone);
    const small = await phone.evaluate(() => Math.min(...[...document.querySelectorAll('.cap rect')].map(r => r.getBoundingClientRect().width)));
    if (small < 44) wrong(`a key is ${small} wide on a phone`);
    await phone.context().close();
    console.log('the KIM-1: its panel clicked, typed on and pasted to; a program that counts, stopped and stepped; Lunar Lander; BASIC, with SAVE and LOAD; a tape of one\'s own; without the panel; and on a phone');
  };
  // 31. The PET
  const pet = async () => {
    await page.goto(PAGE); await page.evaluate(() => localStorage.clear()); await page.reload(); await page.waitForTimeout(1200);
    const lines = () => page.evaluate(() => document.querySelectorAll('#screen > div').length);
    const ready = n => until(`READY. ${n} times`, s => (s.match(/READY\./g) || []).length >= n && s.endsWith('READY.'), 20000);
    await six('3'); await ready(1);
    if (await lines() !== 25) wrong('a PET has 25 lines, and the page has ' + await lines());
    const slow = async text => { await page.keyboard.type(text, { delay: 30 }); await page.keyboard.press('Enter'); await page.waitForTimeout(150); };
    await slow('print 2+2'); await until('4', s => /PRINT 2\+2\n 4\n\nREADY/.test(s));
    await slow('10 print "six times seven is";6*7'); await slow('save "mine",8'); await ready(3);
    for (let i = 0; i < 30 && !(await listed()).some(f => f.startsWith('MINE.PRG')); i++) await page.waitForTimeout(100);       // (the page looks at the card a moment after it was written)
    if (!(await listed()).some(f => f.startsWith('MINE.PRG'))) wrong('the card has no MINE.PRG: ' + await listed());
    await slow('new'); await slow('load "mine",8'); await until('that it is loaded', s => /LOADING\nREADY/.test(s)); await slow('run'); await shows('SIX TIMES SEVEN IS 42');
    await page.click('#reset'); await six('3'); await until('READY.', s => s.endsWith('READY.'), 20000); await slow('list'); await shows('10 PRINT "SIX TIMES');
    // all the signs: of each cell, is anything drawn? And then the same in UTF-8
    await page.selectOption('#prog', 'pet/SIGNS'); await until('the first line', s => s.includes('@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]'), 20000); await page.waitForTimeout(6000);
    const drawn = pictures => page.evaluate(pictures => { const blocks = document.getElementById('blocks'), g = blocks.getContext('2d'), cellW = blocks.width / 80, cellH = blocks.height / 25, out = [];
      for (let n = 64; n < 128; n++) { const r = 3 + 2 * (n >> 5), x = 4 + (n & 31); let sum = 0;
        const d = g.getImageData(Math.round(x * cellW), Math.round(r * cellH), Math.floor(cellW), Math.floor(cellH)).data; for (let i = 3; i < d.length; i += 4) sum += d[i]; out.push(pictures ? d.join() : Math.round(sum / 255)); } return out; }, pictures);
    const first = await drawn(), none = first.map((d, i) => d ? -1 : i + 64).filter(n => n > 0);
    if (none.join() !== '96') wrong('of the PET\'s signs these are not drawn, and only 96, a space, should not be: ' + none);
    const seen = new Map(), alike = []; (await drawn(true)).forEach((d, i) => { if (seen.has(d)) alike.push(`${seen.get(d)} and ${i + 64}`); else seen.set(d, i + 64); });
    if (alike.join() !== '64 and 67') wrong('these signs look the same, and only 64 and 67 should: ' + alike);
    await page.keyboard.press('Tab'); await shows('Signs: UTF-8'); await page.waitForTimeout(1500);
    const second = await drawn(), other = second.map((d, i) => d === first[i] ? 0 : i + 64).filter(n => n && n !== 67);      // (67: a Picoterm has one sign for that and for 64)
    if (other.length) wrong('in UTF-8 these are drawn otherwise: ' + other);
    await page.keyboard.press('Tab'); await shows("Signs: an IBM PC's"); await page.keyboard.press('Tab'); await shows('Signs: plain'); await page.keyboard.press('Tab'); await shows("Signs: a Picoterm's");
    await page.selectOption('#prog', 'pet/LIFE'); await page.waitForTimeout(8000); if (/ERROR|READY/.test(await screen())) wrong('LIFE does not run: ' + await screen());
    const one = await page.evaluate(() => document.getElementById('blocks').toDataURL()); await page.waitForTimeout(700); if (one === await page.evaluate(() => document.getElementById('blocks').toDataURL())) wrong('LIFE stands still');
    await page.keyboard.press('Control+c'); await until('READY., after LIFE', s => s.includes('READY.'));
    await page.selectOption('#prog', 'pet/POKER'); await shows('KEEP WHICH', 30000);
    await page.selectOption('#prog', 'pet/PETFALL'); await shows('press any key', 30000); await page.keyboard.press('b'); await until('the score at the end of petfall', s => /score \d{5}\s+READY/i.test(s) && !/ERROR/.test(s), 60000);
    if (!/Rafael Ostertag[^]*Redistributions in binary form/.test(await said())) wrong('petfall comes without its licence: ' + await said());
    const mine = path.join(TMP, 'my maze.prg'); fs.copyFileSync(path.join(__dirname, '..', 'banks', 'computers', '6502', 'software', 'pet', 'files', 'CATCH.PRG'), mine);
    await page.setInputFiles('#file', mine); if (!await saidSoon(t => t.startsWith('MYMAZE.PRG is on the card'))) wrong('a program from the PC: ' + await said());
    await shows('4 LEFT  6 RIGHT', 20000);
    const rom = path.join(TMP, 'PETB000.ROM'); fs.writeFileSync(rom, Buffer.alloc(4096));
    await page.setInputFiles('#file', rom); if (!await saidSoon(t => t.startsWith('PETB000.ROM is on the card. Still missing: PETC000.ROM, PETD000.ROM'))) wrong('a ROM from the PC: ' + await said());
    await page.click('#reset'); await six('1'); await until('the Apple 1', s => s.endsWith('\\')); if (await lines() !== 24) wrong('the page still has the PET\'s 25 lines');
    for (const [how, device] of [['upright', devices['iPhone 13']], ['sideways', devices['iPhone 13 landscape']]]) {
      const phone = await (await browser.newContext({ ...device })).newPage(); phone.on('pageerror', e => errors.push(e.message));
      await phone.goto(PAGE); await phone.waitForTimeout(800);
      await phone.evaluate(() => document.body.classList.add('menu')); await toggles(11, 'Apple 1, KIM-1, PET, CP/M-65', phone); await phone.evaluate(() => document.body.classList.remove('menu')); await phone.waitForTimeout(600);
      await phone.evaluate(() => { const s = document.getElementById('prog'); s.value = 'pet/CATCH'; s.onchange(); });
      const text = () => phone.evaluate(() => [...document.querySelectorAll('#screen div')].map(d => d.textContent).join('\n'));
      for (let i = 0; i < 200 && !/4 LEFT/.test(await text()); i++) await phone.waitForTimeout(100);
      await phone.waitForTimeout(1500); const basket = async () => (await text()).split('\n').find(l => /\[ \]/.test(l)), was = await basket();
      for (let i = 0; i < 4; i++) { await phone.locator('#touch button:visible, #left button:visible, #right button:visible', { hasText: /^4$/ }).first().tap(); await phone.waitForTimeout(400); }
      if (!was || was === await basket()) wrong(`on a phone ${how} the basket does not move: ${was} and ${await basket()}`);
      const out = await phone.evaluate(() => { const g = document.querySelector('#glass').getBoundingClientRect(), s = document.querySelector('#screen').getBoundingClientRect(); return s.left < g.left - 1 || s.left + s.width * 40 / 80 > g.right + 1 || s.bottom > g.bottom + 1; });
      if (out) wrong(`on a phone ${how} a part of the PET's screen is not seen`);
      if (process.env.SHOTS) await phone.screenshot({ path: path.join(process.env.SHOTS, `pet-${how}.png`) });
      await phone.context().close();
    }
    console.log('the PET: BASIC, SAVE and LOAD, RESET, each of its signs in two sets, LIFE, a .PRG and a ROM from the PC, and a phone upright and sideways');
  };
  // 32. CP/M-65. What is picked runs; a file from the PC goes on its drive and is kept; and a .COM goes to the CP/M that can run it, and to no other
  const cpm65 = async () => {
    const at = path.join(__dirname, '..', 'banks', 'computers'), put = (name, data) => { const file = path.join(TMP, name); fs.writeFileSync(file, data); return file; };
    const sixes = put('SIXES.COM', fs.readFileSync(path.join(at, '6502', 'software', 'cpm65', 'disk', 'LS.COM'))), z80s = put('Z80S.COM', Buffer.from([0xC3, 0, 1, 0xC9, 0xC9, 0xC9, 0xC9, 0xC9])), note = put('note.txt', 'one\ntwo\n');
    const drop = async (file, want) => { await page.setInputFiles('#file', file); if (!await saidSoon(t => want.test(t))) wrong(`${path.basename(file)}: ` + await said()); };
    const has = async (drive, want, not) => { await page.selectOption('#cardwhere', drive); const got = (await listed()).map(f => f.split(' ')[0]); if (!got.includes(want) || got.includes(not)) wrong(`${drive} has no ${want}, or has ${not}: ` + got.join()); };
    await page.goto(PAGE); await page.evaluate(() => localStorage.clear()); await page.reload(); await page.waitForTimeout(1200);
    await toggles(11, 'Apple 1, KIM-1, PET, CP/M-65'); await page.waitForTimeout(600); await page.selectOption('#prog', 'c65/3'); await until('Hello, world!', s => s.includes('Hello, world!') && s.endsWith('A>'), 40000);       // (the assembler)
    await page.selectOption('#prog', 'c65/0'); await until('the directory, at the same prompt', s => s.includes('H        COM') && s.endsWith('A>'), 20000);
    if (!(await listed())[0].startsWith('CPM65: 43 files')) wrong('the head of its list (H.COM and H.SYM are new): ' + (await listed())[0]);
    await drop(note, /^NOTE\.TXT is on drive CPM65:/); await drop(z80s, /did not go on to CPM65: It is a program for an 8080 or a Z80/); await drop(sixes, /^SIXES\.COM is on drive CPM65: Type SIXES/);
    await page.click('#screen'); await page.waitForTimeout(1500); await type('SIXES *.TXT'); await until('SIXES', s => /NOTE +TXT/.test(s) && s.endsWith('A>'), 20000);
    // the other way round: with the Z80's CP/M a 6502's program brings CP/M-65, and a Z80's goes on its own drive
    await toggles(9, 'CP/M on a Z80'); await shows('A>'); await drop(z80s, /^Z80S\.COM is on drive A:/); await has('d0', 'Z80S.COM', 'SIXES.COM');
    await drop(sixes, /^SIXES\.COM is on drive CPM65:/); await until('CP/M-65', s => s.includes('CP/M-65 on VMH11') && s.endsWith('A>'), 20000); await has('d-1', 'SIXES.COM', 'Z80S.COM');
    await page.waitForTimeout(1200); await page.reload(); await page.waitForTimeout(1200); await has('d-1', 'NOTE.TXT', 'Z80S.COM'); await has('d-1', 'H.COM'); await has('d0', 'Z80S.COM', 'NOTE.TXT');
    await six('4'); await shows('A>'); await type('TYPE NOTE.TXT'); await shows('one\ntwo');
    await page.selectOption('#cardwhere', 'd-1'); await page.click('#cardfmt'); await page.click('#cardfmt'); if (!await saidSoon(t => t.startsWith('Drive CPM65: is as it was at the start: 41 files'))) wrong('Format: ' + await said());
    await has('d-1', 'LS.COM', 'NOTE.TXT'); await has('d0', 'Z80S.COM');
    // a folder cpm65 among a person's own files is on its drive from the start, and only on that one
    const top = path.join(TMP, 'own65'), home = path.join(top, 'VMH11', 'simulator'); fs.mkdirSync(home, { recursive: true }); fs.mkdirSync(path.join(top, 'VMH11-files'));
    fs.copyFileSync(path.resolve(__dirname, '..', 'simulator', 'index.html'), path.join(home, 'index.html'));
    fs.writeFileSync(path.join(top, 'VMH11-files', 'files.js'), 'window.MY_FILES = ' + JSON.stringify(Object.entries({ 'cpm65/OWN.TXT': 'mine\n', 'cpm65/BAD.COM': 'an 8080 program', 'cpm/E/TWO.TXT': 'two\n' }).map(([p, text]) => ({ path: p, data: Buffer.from(text).toString('base64') }))));
    await page.goto('file://' + path.join(home, 'index.html')); await page.waitForTimeout(1200);
    if (!/BAD\.COM/.test(await said())) wrong("a Z80's program in the folder cpm65, and nothing is said: " + await said());
    await has('d-1', 'OWN.TXT', 'BAD.COM'); await has('d4', 'TWO.TXT', 'OWN.TXT');
    await six('4'); await shows('A>'); if (!await saidSoon(t => /From your own folder: 1 file on A:/.test(t))) wrong('nothing is said of the folder: ' + await said()); await type('TYPE OWN.TXT'); await shows('mine'); await page.evaluate(() => localStorage.clear());
    for (const [how, device] of [['upright', devices['iPhone 13']], ['sideways', devices['iPhone 13 landscape']]]) {
      const phone = await (await browser.newContext({ ...device })).newPage(); phone.on('pageerror', e => errors.push(e.message));
      await phone.goto(PAGE); await phone.waitForTimeout(800); await phone.evaluate(() => document.body.classList.add('menu')); await toggles(11, 'Apple 1, KIM-1, PET, CP/M-65', phone); await phone.evaluate(() => document.body.classList.remove('menu')); await phone.waitForTimeout(600); await phone.evaluate(() => { const s = document.getElementById('prog'); s.value = 'c65/6'; s.onchange(); });
      const text = () => phone.evaluate(() => [...document.querySelectorAll('#screen div')].map(d => d.textContent).join('\n'));
      for (let i = 0; i < 200 && !/LIFE +Nav/.test(await text()); i++) await phone.waitForTimeout(100);
      if (!/LIFE +Nav/.test(await text())) wrong(`no LIFE on a phone ${how}: ` + await text());
      const key = async name => { await phone.locator('#touch button:visible, #left button:visible, #right button:visible', { hasText: new RegExp(`^${name}$`) }).first().tap(); await phone.waitForTimeout(400); };
      const before = (await text()).replace(/\s/g, ''); await key('t'); await key('d'); if (before === (await text()).replace(/\s/g, '')) wrong(`on a phone ${how} the key t puts no cell`);
      if (process.env.SHOTS) await phone.screenshot({ path: path.join(process.env.SHOTS, `cpm65-${how}.png`) });
      await phone.context().close();
    }
    console.log("CP/M-65: a program assembled and run, a file from the PC that is kept, each .COM on the drive of its own processor only, Format, and a phone upright and sideways");
  };
  // 21. What the machine has in its memory, and what is drawn, dot by dot
  const chip8 = async () => {
    const names = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'banks', 'games', 'chip8', 'chip8.json'))).symbols;
    const cell = (p, name) => p.evaluate(at => vmh11.ram[at], 0xFE00 + names[name]);
    // Each dot's middle and its four edges have to be of the right colour: so nothing shows between two that are lit
    const dots = p => p.evaluate(({ SCR, ROW0, COL0 }) => {
      const c = document.getElementById('blocks'), g = c.getContext('2d'), all = g.getImageData(0, 0, c.width, c.height).data, wide = c.width / 80, high = c.height / 48;
      let wrong = 0, lit = 0;
      const on = (x, y) => all[4 * (y * c.width + x) + 3] === 255;
      for (let y = 0; y < 32; y++) for (let x = 0; x < 64; x++) {
        const want = (vmh11.ram[SCR + 64 * (y >> 1) + x] >> (y & 1) & 1) > 0, x0 = Math.round((COL0 - 1 + x) * wide), x1 = Math.round((COL0 + x) * wide), y0 = Math.round((2 * ROW0 - 2 + y) * high), y1 = Math.round((2 * ROW0 - 1 + y) * high);
        lit += want;
        for (const [a, b] of [[x0, y0], [x1 - 1, y0], [x0, y1 - 1], [x1 - 1, y1 - 1], [x0 + x1 >> 1, y0 + y1 >> 1]]) if (on(a, b) !== want) { wrong++; break; }
      }
      const r = c.getBoundingClientRect();
      return { wrong, lit, size: [r.width / 80, r.height / 48] };
    }, names);
    const same = async (p, what) => {
      let seen;
      for (let i = 0; i < 10; i++) {              // (a game may just have cleared its screen, and then nothing is lit for a moment)
        await p.keyboard.press('p'); await p.waitForTimeout(500);
        seen = await dots(p);
        if (seen.wrong || seen.lit) break;
        await p.keyboard.press('p'); await p.waitForTimeout(300);
      }
      if (seen.wrong || !seen.lit) wrong(`${what}: ${seen.wrong} of the dots are not as the machine has them, and ${seen.lit} are lit`);
      await p.keyboard.press('p');
      return seen;
    };
    await page.goto(PAGE); await page.evaluate(() => localStorage.clear()); await page.goto(PAGE);
    await toggles(17, 'CHIP-8');
    await shows('> Cave Explorer');
    const games = await page.evaluate(() => [...document.querySelectorAll('#prog option')].map(o => o.textContent));
    if (games.length !== 51 || games[13] !== 'Br8kout') wrong(`the menu has ${games.length} lines: ${games.slice(0, 16)}`);
    await page.selectOption('#prog', { label: 'Br8kout' });
    await shows('Br8kout by SharpenedSpoon'); await page.waitForTimeout(1500);
    await same(page, 'Br8kout');
    // (keys 6 to 11 are bits 0 to 2 and 4 to 6 of PK1, as the panel sends them: 7 is bit 1, and 9 is bit 4)
    await page.keyboard.down('d'); await page.keyboard.down('ArrowLeft'); await page.waitForTimeout(150);
    if (await cell(page, 'PK1') !== 0x12) wrong(`D and the arrow to the left are down, and the machine has ${await cell(page, 'PK1')}`);
    await page.keyboard.up('d'); await page.waitForTimeout(150);
    if (await cell(page, 'PK1') !== 0x02) wrong('D is up again, and the machine does not have that');
    await page.keyboard.up('ArrowLeft'); await page.waitForTimeout(150);
    if (await cell(page, 'PK1') !== 0) wrong('all keys are up, and the machine has one down');
    await page.keyboard.press('Tab'); await page.waitForTimeout(700); await page.keyboard.press('Tab');
    await until("the dots as ' . :", s => /[.':]{5}/.test(s));
    await page.keyboard.press('Tab'); await page.waitForTimeout(700); await same(page, 'after all three kinds of dots');
    await page.keyboard.press('Escape'); await shows('Arrows choose'); await shows('> Br8kout');
    await page.keyboard.press('ArrowDown'); await shows('> Carbon8');
    // a file from the PC: a game that lights one dot and goes round for ever, and one that is too long
    const file = path.join(TMP, 'my-game.ch8'), long = path.join(TMP, 'long.ch8');
    fs.writeFileSync(file, Buffer.from('A206D0181206FFFFFFFFFFFFFFFF'.replace('A206D0181206', 'A206D0181204'), 'hex')); fs.writeFileSync(long, Buffer.alloc(3585));
    await page.setInputFiles('#file', long);
    if (!await saidSoon(s => s.includes('SUPER-CHIP'))) wrong('a game that is too long: ' + await said());
    await page.setInputFiles('#file', file);
    await shows('MY-GAME.CH8 by'); await page.waitForTimeout(700); await same(page, 'a game from the PC');
    await toggles(0, 'B8Script'); await page.waitForTimeout(300);
    if (!await page.evaluate(() => document.querySelector('#screen .cur'))) wrong('B8Script has no cursor after a game');
    await toggles(17, 'CHIP-8'); await shows('> Cave Explorer');

    for (const [what, viewport] of [['upright', { width: 390, height: 844 }], ['sideways', { width: 844, height: 390 }]]) {
      const p = await (await browser.newContext({ ...devices['iPhone 13'], viewport, screen: viewport, defaultBrowserType: undefined })).newPage();
      p.on('pageerror', e => errors.push(e.message));
      await p.goto(PAGE);
      const text = () => p.evaluate(() => [...document.querySelectorAll('#screen div')].map(d => d.textContent.trimEnd()).join('\n'));
      const has = async t => { for (let i = 0; i < 100; i++) { if ((await text()).includes(t)) return; await p.waitForTimeout(100); } wrong(`the phone never showed ${t}:\n${await text()}`); };
      await p.evaluate(() => { for (const t of ['sw2', 'sw6']) document.getElementById(t).click(); });
      await has('> Cave Explorer'); await p.waitForTimeout(300);
      const near = await p.evaluate(() => { const g = document.getElementById('glass').getBoundingClientRect(), s = document.getElementById('screen').getBoundingClientRect(); return s.left >= g.left - 1 && s.right <= g.right + 1; });
      if (!near) wrong(`on a phone ${what} the list is cut off`);
      await p.evaluate(() => { const s = document.getElementById('prog'); s.value = 'chip:4'; s.onchange(); });
      await has('down8 by tinaun'); await p.waitForTimeout(1500);
      const seen = await same(p, `on a phone ${what}`);
      const fits = await p.evaluate(({ ROW0, COL0 }) => {           // the dots, and every key that there is, are inside the window
        const b = document.getElementById('blocks').getBoundingClientRect(), w = b.width / 80, out = [];
        if (b.left + (COL0 - 2) * w < -1 || b.left + (COL0 + 64) * w > innerWidth + 1 || b.bottom > innerHeight || b.top < 0) out.push('the dots');
        const keys = [...document.querySelectorAll('.game')].filter(k => k.offsetParent);
        for (const k of keys) { const r = k.getBoundingClientRect(); if (r.left < 0 || r.right > innerWidth || r.top < 0 || r.bottom > innerHeight || r.width < 40 || r.height < 40) out.push(`${k.textContent} ${Math.round(r.width)}x${Math.round(r.height)} at ${Math.round(r.left)},${Math.round(r.top)}`); }
        return { out, keys: keys.length };
      }, names);
      if (fits.out.length || fits.keys !== 16) wrong(`on a phone ${what}: ${fits.keys} keys, and these do not fit: ${fits.out}`);
      if (seen.size[0] < 4.5) wrong(`on a phone ${what} a dot is ${seen.size[0].toFixed(1)} wide`);
      const box = await p.evaluate(() => { const k = [...document.querySelectorAll('.game')].filter(k => k.offsetParent).find(k => k.textContent === 'W'); const r = k.getBoundingClientRect(); return [r.left + r.width / 2, r.top + r.height / 2]; });
      const touch = await p.context().newCDPSession(p);
      await touch.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x: box[0], y: box[1] }] }); await p.waitForTimeout(200);
      if (await cell(p, 'PK0') !== 0x40) wrong(`on a phone ${what}: W is held, and the machine has ${await cell(p, 'PK0')}`);
      await touch.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] }); await p.waitForTimeout(200);
      if (await cell(p, 'PK0') !== 0) wrong(`on a phone ${what}: W was let go, and is still down`);
      if (process.env.SHOTS) await p.screenshot({ path: path.join(process.env.SHOTS, `phone-${what}.png`) });
      console.log(`CHIP-8 on a phone ${what}: a dot is ${seen.size.map(x => x.toFixed(1)).join(' x ')}, and the keys fit and work`);
      await p.close();
    }
    if (process.env.SHOTS) {
      const p = await (await browser.newContext({ viewport: { width: 1280, height: 900 }, deviceScaleFactor: 2 })).newPage();
      await p.goto(PAGE); await p.evaluate(() => { for (const t of ['sw2', 'sw6']) document.getElementById(t).click(); }); await p.waitForTimeout(2500);
      await p.screenshot({ path: path.join(process.env.SHOTS, 'list.png') });
      await p.selectOption('#prog', { label: 'Cave Explorer' }); await p.waitForTimeout(4000); await p.keyboard.press('e'); await p.waitForTimeout(3000);
      await p.screenshot({ path: path.join(process.env.SHOTS, 'game.png') }); await p.close();
    }
    console.log('CHIP-8: the 50 in the menu, one played, every dot as the machine has it, keys held two at once, a file from the PC');
  };
  if (process.argv.includes('--smalltalk')) { await smalltalk(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (process.argv.includes('--prolog')) { await prolog(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (process.argv.includes('--forth')) { await forth(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  // 22
  const text = p => p.evaluate(() => [...document.querySelectorAll('#screen div')].map(d => d.textContent.trimEnd()).join('\n').trimEnd());
  const sees = async (p, what, test, ms = 20000) => { for (let i = 0; i < ms / 100; i++) { if (test(await text(p))) return text(p); await p.waitForTimeout(100); } wrong(`the game never showed ${what}:\n${await text(p)}`); };
  const onPhones = async (n, name, play) => {
    for (const [how, device] of [['upright', devices['iPhone 13']], ['sideways', devices['iPhone 13 landscape']]]) {
      const phone = await (await browser.newContext({ ...device })).newPage();
      phone.on('pageerror', e => errors.push(e.message));
      await phone.goto(PAGE); await phone.waitForTimeout(700);
      await phone.evaluate(() => document.body.classList.add('menu'));
      await toggles(n, name, phone);
      await phone.evaluate(() => document.body.classList.remove('menu'));
      const tap = async label => { await phone.locator('#touch, #left, #right').locator(`button:visible:text-is("${label}")`).first().tap(); await phone.waitForTimeout(80); };
      await play(phone, tap);
      const [box, wide, high] = await phone.evaluate(() => { const r = document.querySelector('#screen').getBoundingClientRect(); return [[r.left, r.top, r.right, r.bottom], innerWidth, innerHeight]; });
      if (box[0] < 0 || box[2] > wide + 1 || box[3] > high + 1) wrong(`a phone held ${how}: the screen is at ${box}, and the phone is ${wide} by ${high}`);
      if (process.env.SHOTS) await phone.screenshot({ path: path.join(process.env.SHOTS, `${name}-${how}.png`) });
      await phone.context().close();
    }
  };
  const reversi = async () => {
    const dots = t => { const out = []; t.split('\n').forEach((row, r) => { if (r >= 2 && r <= 16 && r % 2 === 0) for (let c = 0; c < 8; c++) if (row[7 + 6 * c] === '.') out.push('abcdefgh'[c] + r / 2); }); return out; };
    const mine = t => dots(t).length > 0 || t.includes('The game is over');      // the dots are there when it is your turn
    await page.goto(PAGE); await page.waitForTimeout(700);
    await toggles(19, 'Reversi');
    let t = await sees(page, 'the first dots', t => dots(t).length > 3 || t.includes('The game is over')), moves = 0;
    if (dots(t).join() !== 'd3,c4,f5,e6') wrong('the first moves are ' + dots(t));
    await page.waitForTimeout(1500);
    if (!/Thinking: depth [4-9]/.test(await text(page))) wrong('it does not think on your time:\n' + await text(page));
    while (!t.includes('The game is over')) {
      const all = dots(t), move = all[Math.floor(Math.random() * all.length)], before = t;
      await page.keyboard.type(move); await page.keyboard.press('Enter'); await page.waitForTimeout(150); await page.keyboard.press('Escape');
      await sees(page, `an answer to ${move}`, s => s !== before && mine(s) && !/Your move: \S/.test(s) && !(dots(s).join() === all.join()));
      await page.waitForTimeout(150); t = await text(page); moves++;
      if (process.env.SHOTS && moves === 12) await page.screenshot({ path: path.join(process.env.SHOTS, 'Reversi.png') });
    }
    if (!/The game is over: (I win|you win|a draw)\./.test(t)) wrong(t);
    await onPhones(19, 'Reversi', async (phone, tap) => {
      let t = await sees(phone, 'the first dots', mine);
      for (let i = 0; i < 4; i++) {
        const [move] = dots(t), before = t;
        for (const c of move) await tap(c);
        await sees(phone, 'the move that was tapped', s => s.includes('Your move: ' + move));
        await tap('⌫'); await tap('⌫'); for (const c of move) await tap(c);
        await tap('⏎'); await tap('Now!');
        await sees(phone, 'an answer', s => s !== before && mine(s) && /plays/.test(s) && dots(s).join() !== dots(before).join());
        await phone.waitForTimeout(200); t = await text(phone);
      }
    });
    console.log(`Reversi: it thinks on your time, a whole game of ${moves} moves, and four on a phone, upright and sideways`);
  };
  // Chess: somebody who plays any move that the ROM's own list has (its pages MVF and MVT, and the cell NMOVES: banks/games/chess/chess.asm)
  const chess = async () => {
    const list = p => p.evaluate(() => { const out = []; for (let i = 0; i < vmh11.ram[0xFE30]; i++) { const at = b => 'abcdefgh'[b & 7] + ((b >> 4) - 1), f = vmh11.ram[0x1A00 + i], t = vmh11.ram[0x1B00 + i];
      if (!(f & 8 || t & 8)) out.push(at(f) + at(t)); } return out; });
    const over = t => /Mate: |A draw: /.test(t);
    const turn = (n, was) => s => over(s) || /Thinking: depth \d/.test(s) && /Your move: *$/m.test(s) && s !== was && (s.match(/plays \w+/) || [''])[0] !== n;
    await page.goto(PAGE); await page.waitForTimeout(700);
    await toggles(18, 'Chess');
    let t = await sees(page, 'a depth', s => /Thinking: depth [2-9]/.test(s)), moves = 0;
    if (!/8 \|  r  \|: n :\|  b  \|: q :\|  k  \|: b :\|  n  \|: r :\|/.test(t) || !/You are White/.test(t)) wrong('the first position:\n' + t);
    while (!over(t) && moves < 60) {
      const all = await list(page), move = all[Math.floor(Math.random() * all.length)], before = t;
      await page.keyboard.type(move); await page.keyboard.press('Enter'); await page.waitForTimeout(250); await page.keyboard.press('Escape');
      await sees(page, `an answer to ${move}`, s => over(s) || /Black plays/.test(s) && /Your move: *$/m.test(s) && s.split('\n').slice(1, 18).join() !== before.split('\n').slice(1, 18).join() && !/\[[A-Z]\]/.test(s));
      await page.waitForTimeout(250); t = await text(page); moves++;
      if (process.env.SHOTS && moves === 5) await page.screenshot({ path: path.join(process.env.SHOTS, 'Chess.png') });
    }
    const end = (t.match(/^(Mate|A draw).*$/m) || ['not over yet'])[0];
    await onPhones(18, 'Chess', async (phone, tap) => {
      await sees(phone, 'a depth', s => /Thinking: depth [2-9]/.test(s));
      for (const wish of ['e2e4', 'd2d3', 'a2a3']) {                                       // (after some answers one of them is not allowed: then any other)
        const all = await list(phone), move = all.includes(wish) ? wish : all[0];
        for (const c of move) await tap(c);
        await sees(phone, 'the move that was tapped', s => s.includes('Your move: ' + move));
        await tap('⏎'); await phone.waitForTimeout(300); await tap('Now!');
        await sees(phone, 'an answer', s => /Black plays/.test(s) && !/\[[A-Z]\]/.test(s) && /Your move: *$/m.test(s));
      }
    });
    console.log(`Chess: it thinks on your time, a game of ${moves} moves (${end}), and three on a phone, upright and sideways`);
  };
  if (process.argv.includes('--games')) { await reversi(); await chess(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (process.argv.length < 3 && has('reversi')) { await reversi(); await chess(); }
  const zx81 = async () => {
    const names = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'banks', 'computers', 'zx81', 'zx81.json'))).symbols;
    const down = p => p.evaluate(at => vmh11.ram[at] !== 0xFF, 0xFE00 + names.COL1);
    const near = s => s.split('\n').map(line => line.slice(0, 64).replace(/ /g, '')).join('\n');            // (each of its characters is two of ours)
    const has = (text, ms = 15000) => until(JSON.stringify(text), s => near(s).includes(text), ms);
    await page.goto(PAGE); await page.evaluate(() => localStorage.clear()); await page.goto(PAGE);
    await toggles(15, 'ZX81');
    await until('the K', s => near(s).trimEnd().endsWith('K'), 15000);
    await page.keyboard.type('p"hello"\n'); await has('HELLO'); await has('0/0');
    await page.keyboard.type('10p"hi"\n20g10\nr\n'); await has('HI\nHI\nHI');
    await page.keyboard.press('Control+c'); await has('D/');
    const programs = await page.evaluate(() => [...document.querySelectorAll('#prog option')].map(o => o.textContent));
    if (programs.length !== 20 || programs[1] !== '1k MazezaM') wrong(`the menu has ${programs.length} lines: ${programs}`);
    await page.selectOption('#prog', { label: 'Guess a number, in BASIC' }); await has('WHATISIT?');
    await page.selectOption('#prog', { label: '1k MazezaM' }); await has('PRESSANYKEY');
    await page.keyboard.press('Enter'); await page.waitForTimeout(700);
    await page.keyboard.down('p'); await page.waitForTimeout(600);
    if (!await down(page)) wrong('P is held, and the ZX81 has no key down');
    await page.keyboard.up('p'); await page.waitForTimeout(200);
    if (await down(page)) wrong('P is up again, and the ZX81 has a key down');
    await has('IO');                              // the person is one step inside the door
    await page.setInputFiles('#file', path.join(__dirname, '..', 'README.md'));
    if (!await saidSoon(s => s.includes('is no program for the ZX81'))) wrong('a file that is no program: ' + await said());
    const mine = path.join(TMP, 'my guess.p');
    fs.copyFileSync(path.join(__dirname, '..', 'banks', 'computers', 'zx81', 'software', 'programs', 'GUESS.P'), mine);
    await page.setInputFiles('#file', mine);
    if (!await saidSoon(s => s.startsWith('MYGUESS.P'))) wrong('a program from the PC: ' + await said());
    await has('WHATISIT?');
    for (const [what, viewport] of [['upright', { width: 390, height: 844 }], ['sideways', { width: 844, height: 390 }]]) {
      const p = await (await browser.newContext({ ...devices['iPhone 13'], viewport, screen: viewport, defaultBrowserType: undefined })).newPage();
      p.on('pageerror', e => errors.push(e.message));
      await p.goto(PAGE);
      const all = () => p.evaluate(() => [...document.querySelectorAll('#screen div')].map(d => d.textContent.trimEnd()).join('\n'));
      const sees = async t => { for (let i = 0; i < 150; i++) { if (near(await all()).includes(t)) return; await p.waitForTimeout(100); } wrong(`the phone never showed ${t}:\n${await all()}`); };
      await p.evaluate(() => { for (const t of ['sw2', 'sw3', 'sw4', 'sw5']) document.getElementById(t).click(); });
      await p.waitForTimeout(500);
      await p.evaluate(() => { const s = document.getElementById('prog'); s.value = 'zx81:MAZEZAM.P'; s.onchange(); });
      await sees('PRESSANYKEY');
      const tap = async label => { await p.locator('.game:visible', { hasText: label }).tap(); await p.waitForTimeout(700); };
      await tap('⏎'); await tap('P'); await sees('IO');
      const out = await p.evaluate(() => [...document.querySelectorAll('.game')].map(b => b.getBoundingClientRect()).filter(r => r.width && (r.left < 0 || r.right > innerWidth || r.top < 0 || r.bottom > innerHeight)).length);
      if (out) wrong(`on a phone ${what} ${out} of the keys are outside the window`);
      await p.context().close();
    }
    console.log('the ZX81: PRINT, a program and BREAK, its programs from the menu, a key that is held, a .P from the PC, and a phone upright and sideways');
  };
  const riscv = async () => {
    await page.goto(PAGE); await page.evaluate(() => localStorage.clear()); await page.goto(PAGE);
    await toggles(12, 'RISC-V');
    await shows('HELLO'); await shows('GUESS');
    await page.selectOption('#prog', { label: 'HELLO.RV' }); await shows('What is your name?');
    await page.keyboard.type('Robb\n'); await shows('12 squared is'); await shows('A key goes on');
    await page.keyboard.press('Enter'); await until('the list', s => s.trimEnd().endsWith('>'), 15000);
    await page.keyboard.type('gu\n'); await shows('1 to 100');
    await page.keyboard.press('Control+c'); await shows('A key goes on');
    await page.selectOption('#prog', { label: '2048.RV' }); await shows('The arrows, r again'); await page.keyboard.press('ArrowUp'); await page.keyboard.press('ArrowLeft');
    if (!await saidSoon(s => s.startsWith('2048: the game'))) wrong('what the page says to 2048: ' + await said());
    await page.selectOption('#prog', { label: 'QR.RV' }); await shows('What should it say?'); await page.keyboard.type('HELLO\n'); await shows('ÛÜÜÜÛ');           // (the codes of CP437's blocks, as screen() has them)
    await page.keyboard.press('Tab'); await page.keyboard.press('Enter'); await shows('A key goes on');
    await page.selectOption('#prog', { label: 'C4.RV' }); await shows('Which one?'); await page.keyboard.type('nim\n'); await shows('How many do you take?'); await page.keyboard.type('1'); await shows('I take');
    await page.keyboard.press('Control+c'); await shows('A key goes on');
    await page.keyboard.press('Enter'); await until('the list', s => s.trimEnd().endsWith('>'), 15000);
    await page.keyboard.type('c4 guess\n'); await shows('does not know "static"'); await shows('with rvcc.py');
    await page.setInputFiles('#file', path.join(__dirname, '..', 'README.md'));
    if (!await saidSoon(s => s.includes('is no program for the RISC-V'))) wrong('a file that is no program: ' + await said());
    const own = path.join(TMP, 'my own.rv'), source = path.join(TMP, 'mine.c');
    fs.copyFileSync(path.join(__dirname, '..', 'banks', 'computers', 'riscv', 'programs', 'HELLO.RV'), own);
    fs.writeFileSync(source, 'int main(void) { return 0; }\n');
    await page.setInputFiles('#file', source);
    if (!await saidSoon(s => s.startsWith('MINE.C is on the card'))) wrong('a source from the PC: ' + await said());
    await toggles(0, 'B8Script');
    await page.setInputFiles('#file', own);       // from another ROM bank: the page goes to this one
    if (!await saidSoon(s => s.startsWith('MYOWN.RV'))) wrong('a program from the PC: ' + await said());
    await shows('What is your name?');
    console.log('the RISC-V: its list, a program from the menu and one by its name, Ctrl-C, 2048, a QR code, a game that C4 compiles, and a .C and a .RV from the PC');
  };
  if (process.argv.includes('--riscv')) { await riscv(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (process.argv.length < 3 && has('riscv')) await riscv();
  if (process.argv.includes('--zx81')) { await zx81(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (process.argv.length < 3 && has('zx81')) await zx81();
  if (process.argv.includes('--chip8')) { await chip8(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (process.argv.length < 3 && has('chip8')) await chip8();
  if (process.argv.some(a => a.startsWith('--elf'))) { if (!process.argv.includes('--elf=games')) await elf(); if (!process.argv.includes('--elf=os')) await elfGames(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (process.argv.includes('--os8')) { await os8(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (everyPart && has('os8')) await os8();
  if (everyPart && has('elf')) { await elf(); await elfGames(); }
  if (process.argv.includes('--unix')) { await unix(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (everyPart && has('unix')) await unix();
  if (process.argv.includes('--cpm65')) { await cpm65(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (process.argv.includes('--pet')) { await pet(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (process.argv.includes('--kim1')) { await kim1(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (everyPart && has('6502')) { await kim1(); await pet(); await cpm65(); }
  if (process.argv.includes('--basic')) { await basic(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (everyPart && has('basic')) await basic();
  if (process.argv.length < 3 && has('forth')) await forth();
  // 18
  const edit = async () => {
    const fresh = async p => { await p.goto(PAGE); await p.evaluate(() => localStorage.clear()); await p.reload(); await p.waitForTimeout(1200); await toggles(26, 'Text editor', p); };
    await fresh(page);
    await until('the list', s => s.startsWith('VMH11 EDITOR    Texts and others') && s.includes('  (new text)') && s.includes('> ') && s.endsWith('Esc: back to the text'));
    await page.keyboard.press('Tab'); await shows('CHIP-8 games'); await page.keyboard.press('z');                // the list of the folders, and a letter of it
    await until('Zork\'s folder', s => s.startsWith('VMH11 EDITOR    Zork and others') && s.includes('> ZORK1.Z3'));
    if (!(await said()).startsWith('The text editor,')) wrong('the line under the screen is ' + await said());
    await page.keyboard.press('Enter'); await shows('Too big (room: 50176): 86838');
    const key = async (...keys) => { for (const k of keys) await page.keyboard.press(k); };
    await page.keyboard.type('1 "Hello from the editor"$\n2 3 4+#x');
    await key('Backspace', 'ArrowUp', 'End', 'ArrowLeft', 'ArrowLeft', 'Delete', 'Control+z', 'ArrowDown', 'Home');
    await until('two lines and a name for them', s => s.startsWith('1 "Hello from the editor"$\n2 3 4+#\n') && s.includes('(no name)    not saved  Line 2     Col 1'));
    await key('Control+c'); await key('Alt+v');         // (Ctrl-V is the browser's, and pastes)
    await key('Control+z', 'Control+Home', 'Alt+t'); await until('the copy taken back', s => /Line 1 +Col 1/.test(s) && !/\n2 .*\n2 /.test(s));
    await key('Control+s'); await shows('Save as:'); await page.keyboard.type('hello.b8s'); await shows('Save as: HELLO.B8S'); await key('Enter'); await shows('HELLO.B8S    saved');
    await page.waitForTimeout(700); await page.selectOption('#cardwhere', 'B8S');
    if (!(await listed()).some(f => f.startsWith('HELLO.B8S'))) wrong('the list by the card has no HELLO.B8S: ' + await listed());
    // B8Script loads what was written here
    await toggles(0, 'B8Script'); await page.waitForTimeout(700);
    await page.keyboard.type('hello'.toUpperCase()); await key('Control+o'); await page.waitForTimeout(1500); await key('Control+g'); await until('it to run', s => /Hello from the editor\s*7/.test(s));
    // a file from the PC, RESET, and find
    await toggles(26, 'Text editor'); await shows('(new text)');
    fs.writeFileSync(path.join(TMP, 'letter.txt'), 'Dear Robb,\r\n\r\n' + 'This line is a good deal longer than the screen is wide, and so the editor shows it in two rows. '.repeat(2) + '\r\nYours\r\n');
    await page.setInputFiles('#file', path.join(TMP, 'letter.txt'));
    if (!await saidSoon(s => s === 'LETTER.TXT is on the card. Ctrl-O lists it, in folder TXT.')) wrong('the page said ' + await said());
    await key('Control+o'); await shows('LETTER.TXT');
    for (let i = 0; i < 60 && !(await screen()).includes('> LETTER.TXT'); i++) { await key('ArrowRight'); await page.waitForTimeout(200); }
    await until('it chosen', s => s.includes('> LETTER.TXT'));
    await key('Enter'); await shows('Dear Robb,');
    await key('Control+f'); await shows('Find:'); await page.keyboard.type('yours'); await key('Enter'); await until('line 4', s => /Line 4 +Col 1/.test(s));
    await page.keyboard.type('Truly y'); await key('Delete'); await shows('Truly yours');
    await page.click('#reset'); await shows('From before the RESET: not saved!'); await shows('Truly yours');
    await page.evaluate(() => { const d = new DataTransfer(); d.setData('text', 'pasted one\r\npasted two\r\n'); dispatchEvent(new ClipboardEvent('paste', { clipboardData: d })); });
    await until('what was pasted', s => /pasted one\npasted two\n/.test(s));
    await key('Control+s'); await until('it saved', s => /LETTER.TXT +saved/.test(s));
    // the menus, a block, Replace in it, and all of that taken back and done again
    await key('Alt+t', 'Escape'); await until('the menus', s => /^ File +Edit +Search/.test(s) && s.includes('Save as') && s.includes('^A'));
    await key('e'); await until('the menu Edit', s => s.includes('Undo ') && s.includes('Redo '));
    await key('ArrowRight', 'ArrowDown'); await until('the menu Search', s => s.includes('Replace') && s.includes('^R'));
    await key('Escape'); await until('no menu', s => !s.includes('^R') && s.startsWith('Dear Robb,') && s.trimEnd().endsWith('Esc menu'));      // (the bottom line is drawn last)
    const before = await screen();
    await key('Control+k', 'ArrowDown', 'ArrowDown', 'ArrowDown'); await shows('letters marked');
    await key('Control+r'); await shows('Replace (capitals count):'); await page.keyboard.type('is'); await key('Enter'); await shows('Put there (or nothing):'); await page.keyboard.type('was'); await key('Enter');
    await shows('Replace this one? Y, N, A'); await key('y', 'a'); await until('all of them', s => s.includes('Replaced: ') && s.includes('Thwas line was a good deal'));
    await key('Control+z'); await until('it taken back', s => s.includes('This line is a good deal') && !s.includes('was'));
    await key('Control+y'); await until('it done again', s => s.includes('Thwas line was a good deal'));
    await key('Control+z'); await until('the text as it was', s => s.split('\n').slice(0, 23).join() === before.split('\n').slice(0, 23).join());
    // a block indented, keys recorded and played (Ctrl-P is not the browser's here), the block saved, and that file put in at the cursor
    await key('Alt+t', 'Control+k', 'ArrowDown', 'Escape', 'c', 'i'); await until('it indented', s => s.startsWith('  Dear Robb,')); await key('Control+z'); await until('that taken back', s => s.startsWith('Dear Robb,'));
    await key('Alt+t', 'Escape', 'k', 'r'); await shows('Recording. Esc K R ends it'); await page.keyboard.type('> '); await key('ArrowDown', 'Home', 'Escape', 'k', 'r'); await shows('Recorded. Ctrl-P plays it');
    await key('Control+p', 'Control+p'); await until('it played twice', s => s.startsWith('> Dear Robb,\n>\n> This') || s.startsWith('> Dear Robb,\n> \n> This'));
    await key('Control+z', 'Control+z'); await until('one of them left', s => s.startsWith('> Dear Robb,\n\nThis'));
    await key('Alt+t', 'Control+k', 'ArrowDown', 'Escape', 'f', 'b'); await shows('Save the block as:'); await page.keyboard.type('part.txt'); await key('Enter'); await shows('The block is saved');
    await key('Escape', 'Escape', 'Escape', 'f', 'p'); await until('the list', s => s.startsWith('VMH11 EDITOR'));
    for (let i = 0; i < 60 && !(await screen()).includes('> PART.TXT'); i++) { await key('ArrowRight'); await page.waitForTimeout(200); }
    await key('Enter'); await until('the file put in', s => s.startsWith('> Dear Robb,\n> Dear Robb,\n\nThis') && s.includes('LETTER.TXT'));
    // a phone
    for (const [how, device] of [['upright', devices['iPhone 13']], ['sideways', devices['iPhone 13 landscape']]]) {
      const phone = await (await browser.newContext({ ...device })).newPage();
      phone.on('pageerror', e => errors.push(e.message));
      await phone.goto(PAGE); await phone.waitForTimeout(1000);
      await phone.evaluate(() => document.body.classList.add('menu'));
      await toggles(26, 'Text editor', phone);
      await phone.evaluate(() => document.body.classList.remove('menu')); await phone.waitForTimeout(1500);
      const text = () => phone.evaluate(() => [...document.querySelectorAll('#screen div')].map(d => d.textContent.trimEnd()).join('\n').trimEnd());
      const sees = async (what, test) => { for (let i = 0; i < 80; i++) { if (test(await text())) return; await phone.waitForTimeout(100); } wrong(`a phone held ${how} never showed ${what}:\n${await text()}`); };
      const keys = '#touch, #keys, #left, #right';         // (the panel has a Save of its own, and it is not this one)
      const tap = async label => { await phone.locator(keys).locator(`button:visible:text-is("${label}")`).first().tap(); await phone.waitForTimeout(150); };
      await sees('the list', s => s.includes('(new text)'));
      await tap('⇥'); await sees('the list of the folders', s => s.includes('CHIP-8 games')); await tap('↓'); await tap('⏎'); await sees('the next folder', s => s.startsWith('VMH11 EDITOR    B8Script') && s.includes('NIBBLE.B8S'));
      await tap('⇥'); await sees('the list again', s => s.includes('CHIP-8 games')); await tap('↑'); await tap('⏎'); await sees('the first again', s => s.startsWith('VMH11 EDITOR    Texts'));
      await tap('↓'); await tap('↑'); await tap('Home'); await tap('⏎');
      await sees('an empty text', s => s.includes('(no name)'));
      await phone.locator('#kbd').pressSequentially('from a phone');
      await sees('what was typed', s => s.startsWith('from a phone'));
      const [screenBox, bottom, wide, high] = await phone.evaluate(() => { const b = e => { const r = e.getBoundingClientRect(); return [r.left, r.top, r.right, r.bottom]; }; return [b(document.querySelector('#screen')), b(document.querySelectorAll('#screen div')[23]), innerWidth, innerHeight]; });
      if (screenBox[0] < 0 || screenBox[2] > wide + 1 || bottom[3] > high) wrong(`a phone held ${how}: the screen is at ${screenBox}, its last line ends at ${bottom[3]}, and the phone is ${wide} by ${high}`);
      for (const b of ['Save', 'Mark', 'Find', 'Undo', 'Cut', 'Copy', 'Paste', 'Home', 'End', 'PgUp', 'PgDn', 'Del', ...(how === 'sideways' ? ['⇥', 'Keyboard'] : []), '←', '→', '↑', '↓', '⌫', '⏎', 'Esc']) {
        const box = await phone.locator(keys).locator(`button:visible:text-is("${b}")`).first().boundingBox();
        if (!box || box.x < 0 || box.y < 0 || box.x + box.width > wide + 1 || box.y + box.height > high + 1) wrong(`a phone held ${how}: the button ${b} is at ${JSON.stringify(box)}, and the phone is ${wide} by ${high}`);
      }
      if (await phone.evaluate(() => { const s = document.querySelector('#say').getBoundingClientRect(), r = document.querySelector('#glass').getBoundingClientRect(); return s.height > 0 && s.bottom > r.top + 1; })) wrong(`a phone held ${how}: the line of help lies over the terminal`);
      await tap('Home'); await tap('Del'); await sees('a letter less', s => s.startsWith('rom a phone')); await tap('Undo'); await sees('it back', s => s.startsWith('from a phone'));
      await tap('Esc'); await sees('the menus', s => /^ File +Edit +Search/.test(s)); await phone.locator('#kbd').pressSequentially('ea'); await sees('all of it marked', s => s.includes('letters marked')); await tap('Cut'); await sees('it cut', s => !s.includes('from a phone')); await tap('Undo'); await sees('it back again', s => s.startsWith('from a phone'));
      await tap('Save'); await sees('the question', s => s.includes('Save as:'));
      if (process.env.SHOTS) await phone.screenshot({ path: path.join(process.env.SHOTS, `phone-${how}.png`) });
      await phone.context().close();
    }
    console.log('the text editor: its list, a program written, saved, and run by B8Script, RESET brings a text back, a file from the PC opens, and a phone shows it all, upright and sideways');
  };
  // 27
  const term = async () => {
    const at = Object.fromEntries(['RBASE', 'ROWT'].map(n => [n, JSON.parse(execFileSync('python3', ['-c', `import sys; sys.path.insert(0, 'tools'); import harness_vmh11; print(harness_vmh11.symbols('term')['${n}'])`], { cwd: path.join(__dirname, '..') }).toString())]));
    const key = async (...keys) => { for (const k of keys) { await page.keyboard.press(k); await page.waitForTimeout(40); } };
    const type = async text => { await page.keyboard.type(text); await key('Enter'); };
    const shows = text => until(JSON.stringify(text), s => s.includes(text), 15000);
    const same = async what => {        // the screen here, and the copy in the machine's memory: one page for each row, and the page's numbers are in a ring
      await page.waitForTimeout(300);
      const bad = await page.evaluate(({ RBASE, ROWT }) => {
        const ram = vmh11.ram, hold = [], lines = [...document.querySelectorAll('#screen div')];
        for (let r = 0; r < 24; r++) for (let c = 0; c < 80; c++) {
          const row = ram[ROWT + (ram[0xFE00 + RBASE] + r & 255)] << 8, want = ram[row + c], have = lines[r].textContent[c] || ' ';
          if (want >= 32 && want !== 127 && ![0xB0, 0xB1, 0xB2, 0xDB, 0xDC, 0xDD, 0xDF].includes(want) && PC_LETTERS[want] !== have) hold.push([r, c, want, have]);
        }
        return hold.slice(0, 3);
      }, at);
      if (bad.length) wrong(`the terminal, ${what}: row, column, the copy and the screen: ${JSON.stringify(bad)}`);
    };
    const hangUp = async () => { await key('Control+]', 'c', 'h'); await shows('The call has ended'); };
    await page.goto(PAGE); await page.evaluate(() => localStorage.clear()); await page.reload(); await page.waitForTimeout(1200);
    if (await page.evaluate(() => vmh11.second.there)) wrong('B8Script has the second UART');
    await toggles(29, 'Terminal'); await shows('Eleven Chips BBS');
    if (!(await said()).startsWith('The terminal,')) wrong('the line under the screen is ' + await said());
    await key('Enter'); await shows('Your name'); await same('the welcome');
    await type('Robb'); await shows('Welcome, Robb.'); await key('Space'); await shows('[G] Goodbye'); await same('the menu');
    await key('c'); await shows('blinking'); await same('the colors');
    await key('Control+]'); await shows('Eleven Chips BBS'); await shows('Esc: back'); await key('ArrowRight', 'ArrowDown', 'Escape'); await until('the colors again', s => s.includes('blinking') && !s.includes('Esc: back')); await same('the colors, after a menu');
    if (process.env.SHOTS) await page.screenshot({ path: path.join(process.env.SHOTS, 'term.png') });
    await key('Space'); await shows('[M] Messages'); await key('m'); for (const n of ['Where am I?', 'The real ones', 'Which key is whose']) { await shows(n); await same(n); await key('n'); }
    await key('q'); await shows('[E] Eleven'); await key('e'); await shows('You begin.');
    for (let i = 0; i < 5 && !/last one\. (You|I) win|last one\. I win/.test(await screen()); i++) { await key(i ? '1' : '3'); await page.waitForTimeout(300); }
    await same('the game'); await hangUp();
    // files: a download by YMODEM and by XMODEM, a capture, looking back, a page of the web. And what came runs in BASIC
    await key('Enter'); await shows('Your name'); await key('Control+]', 'f', 'c'); await shows('Capture into'); await type('bbs.txt'); await type('Robb'); await shows('Welcome'); await key('Space'); await shows('[F] Files');
    for (const [how, name] of [['y', ''], ['x', 'game2.bas']]) {
      await key('f'); await shows('[Y] get it'); await key(how); await shows('Ctrl-X ends it'); await key('Control+]', 'f', 'r'); await shows('Keep it as'); await type(name); await shows('Done.  Any key'); await key('Space');
      await shows('You have it'); await same('after a file'); await key('Space'); await shows('[F] Files');
    }
    await key('f'); await shows('[Y] get it'); await key('y'); await shows('Ctrl-X ends it'); await key('Control+x'); await shows('It was ended'); await key('Space'); await shows('[F] Files');
    await key('Control+]', 's', 'b'); await shows('PgUp PgDn'); await key('Home'); await shows('It waits for you'); await key('Escape'); await until('the menu again', s => s.includes('[G] Goodbye') && !s.includes('PgUp PgDn')); await same('after looking back');
    await key('Control+]', 'f', 'c'); await shows('What was captured is on the card'); await key('Space'); await hangUp();
    await key('Escape', 'f', 'w'); await shows('http://'); await type('bbs.page/eleven.txt'); await shows('Keep it as'); await type('web.txt'); await shows('Done.  Any key'); await key('Space'); await shows('The phone book');
    const kept = await page.evaluate(() => { const of = (n, f) => pcText(vmh11.card.read(n, f)); function pcText(b) { return String.fromCharCode(...b); } return [of('BBS.TXT', 'TXT'), of('WEB.TXT', 'TXT'), of('ELEVEN.BAS', 'BAS'), of('GAME2.BAS', 'BAS'), ELEVEN, WEB['bbs.page/eleven.txt']]; });
    if (kept[2] !== kept[4] || kept[3] !== kept[4]) wrong('ELEVEN.BAS came as ' + JSON.stringify(kept[2].slice(0, 200)));
    if (kept[1] !== kept[5]) wrong('WEB.TXT came as ' + JSON.stringify(kept[1]));
    if (!kept[0].includes('This BBS is only in this web page,') || !kept[0].includes('You have it.') || /[^\x20-\x7e\r\n]/.test(kept[0])) wrong('the capture has ' + JSON.stringify(kept[0].slice(0, 400)));
    await toggles(1, 'BASIC'); await until('BASIC', s => /ready|ok|basic/i.test(s)); await page.waitForTimeout(500); await type('LOAD "ELEVEN"'); await page.waitForTimeout(700); await type('RUN'); await shows('HOW MANY'); await type('3'); await shows('I TAKE 4'.slice(0, 6)); await shows('LEFT.');
    console.log('the terminal: two files, a capture and a page of the web are on the card, and the BBS\'s game runs in BASIC');
    await toggles(29, 'Terminal'); await shows('Eleven Chips BBS');
    await key('ArrowDown', 'Enter'); await shows('login:'); await type('robb'); await shows('Password:'); await type('secret'); await shows('robb@linux');
    if ((await screen()).includes('secret')) wrong('the password is on the screen');
    await type('cat readme.txt'); await shows('UTF-8'); await same('cat');
    await type('vi numbers.txt'); await shows('200 lines'); for (let i = 0; i < 30; i++) await page.keyboard.press('ArrowDown'); await shows('31 times 31'); await same('vi, after it scrolled');
    for (let i = 0; i < 25; i++) await page.keyboard.press('k'); await shows('6 times 6'); await same('vi, after it scrolled back');
    await key('d', 'd', 'o'); await page.keyboard.type('one more'); await key('Escape'); await until('one more, and no INSERT', s => s.includes('one more') && !s.includes('INSERT')); await same('vi, a line gone and a line come');
    await key('Control+f', 'Control+f', 'Control+b'); await same('vi, pages'); await type(':wq'); await shows('$'); await type('cat numbers.txt'); await shows('200 times 200'); await same('cat of all of it');
    await type('less numbers.txt'); await key('Space', 'Space', 'b', 'j', 'j', 'k'); await same('less'); await key('q'); await type('top'); await shows('nothing of this is real'); await page.waitForTimeout(2500); await same('top'); await key('q');
    await type('exit'); await shows('The call has ended. Any key'); await key('Space'); await shows('The phone book');
    await key('ArrowDown', 'Enter'); await shows('NO ANSWER'); if (!(await said()).startsWith("This page can't call")) wrong('the page said ' + await said());
    await page.click('#reset'); await shows('Enter: call');
    await toggles(27, 'Spreadsheet'); if (await page.evaluate(() => vmh11.second.there)) wrong('the spreadsheet has the second UART');
    for (const [how, device] of [['upright', devices['iPhone 13']], ['sideways', devices['iPhone 13 landscape']]]) {
      const phone = await (await browser.newContext({ ...device })).newPage();
      phone.on('pageerror', e => errors.push(e.message));
      await phone.goto(PAGE); await phone.waitForTimeout(1000);
      await phone.evaluate(() => document.body.classList.add('menu')); await toggles(29, 'Terminal', phone); await phone.evaluate(() => document.body.classList.remove('menu'));
      const text = () => phone.evaluate(() => [...document.querySelectorAll('#screen div')].map(d => d.textContent.trimEnd()).join('\n').trimEnd());
      const sees = async what => { for (let i = 0; i < 100; i++) { if ((await text()).includes(what)) return; await phone.waitForTimeout(100); } wrong(`a phone held ${how} never showed ${what}:\n${await text()}`); };
      const tap = async label => { await phone.locator('#touch, #keys, #left, #right').locator(`button:visible:text-is("${label}")`).first().tap(); await phone.waitForTimeout(150); };
      await sees('Eleven Chips BBS'); await tap('⏎'); await sees('Your name'); await tap('⏎'); await sees('Welcome, Somebody'); await tap('Ctrl-]'); await sees('Esc: back'); await tap('Esc'); await tap('⏎'); await sees('[G] Goodbye');
      if (process.env.SHOTS) await phone.screenshot({ path: path.join(process.env.SHOTS, `term-${how}.png`) });
      await phone.context().close();
    }
    console.log('the terminal: the BBS and the Linux machine in the page, each screen the same as the copy in the machine, the menus over them, and a phone upright and sideways');
  };
  const sheet = async () => {
    const list = s => s.startsWith('VMH11 SHEET. The files') && ['BUDGET.CSV', 'PARTS.CSV', 'WORDS.CSV'].every(f => s.includes(f));
    const cell = (s, row) => s.split('\n')[row + 1] || '';      // (above the rows are the line that is typed in, and the columns' letters)
    await page.goto(PAGE); await page.evaluate(() => localStorage.clear()); await page.reload(); await page.waitForTimeout(1200); await toggles(27, 'Spreadsheet');
    await until('the list', list);
    if (!(await said()).startsWith('The spreadsheet.')) wrong('the line under the screen is ' + await said());
    const key = async (...keys) => { for (const k of keys) await page.keyboard.press(k); };
    const downs = (s, name) => s.split('\n').findIndex(l => l.trim() === name) - 2;      // the title, (new sheet), and then the first file, which is chosen at first
    const choose = async name => { const n = downs(await screen(), name); for (let i = 0; i < n; i++) await key('ArrowDown'); await key('Enter'); };
    await choose('BUDGET.CSV'); await until('the budget', s => /Total +\$2,365.00 \$2,314.40/.test(cell(s, 11)));
    if (process.env.SHOTS) await page.screenshot({ path: path.join(process.env.SHOTS, 'sheet.png') });
    await key('ArrowRight', 'ArrowRight', 'ArrowDown', 'ArrowDown'); await page.keyboard.type('$586.35'); await key('Enter');
    await until('another sum', s => /\$2,414.40 +-\$49.40/.test(cell(s, 11)) && s.includes('not saved'));
    await key('Control+z'); await until('the first again', s => /\$2,314.40/.test(cell(s, 11)));
    await key('Control+y'); await until('it done again', s => /\$2,414.40/.test(cell(s, 11))); await key('Control+z'); await until('and taken back', s => /\$2,314.40/.test(cell(s, 11)));
    // the menus: a row goes in, by its letters, and by the arrows it goes out again. And after a RESET the sheet is there
    await key('Escape'); await until('the menus', s => /^ File +Edit +Search +Table/.test(s) && s.includes('Save as') && s.includes('^A'));
    await key('t'); await until('the menu Table', s => s.includes('Sort A to Z')); await key('i'); await until('a row more', s => /\$2,314.40/.test(cell(s, 12)) && !s.includes('Sort A to Z'));
    await key('Escape'); await until('the same menu', s => s.includes('Sort A to Z')); await key('ArrowDown', 'Enter'); await until('a row less', s => /\$2,314.40/.test(cell(s, 11)));
    await page.click('#reset'); await until('it after a RESET', s => s.includes('from before the RESET') && /\$2,314.40/.test(cell(s, 11)));
    await key('ArrowRight', 'ArrowRight', 'ArrowDown', 'ArrowDown');
    await key('Control+c', 'End', 'ArrowRight', 'Alt+v'); await until('a copy', s => /21.0% +\$486.35/.test(cell(s, 3)));
    await key('Delete', 'Home', 'PageDown', 'PageUp', 'Control+s'); await until('it saved', s => s.endsWith('Saved'));
    await page.waitForTimeout(500); await page.selectOption('#cardwhere', 'TXT');
    if (!(await listed()).some(f => f.startsWith('FUNCTION.TXT'))) wrong('the list by the card has no FUNCTION.TXT: ' + await listed());
    fs.writeFileSync(path.join(TMP, 'mine.csv'), 'a,b\r\n2,=A2*21\r\n,"=COS(0)+LEFT(""7x"",1)"\r\n');
    await toggles(0, 'B8Script'); await page.waitForTimeout(500); await page.setInputFiles('#file', path.join(TMP, 'mine.csv'));
    if (!await saidSoon(s => s === 'MINE.CSV is on the card. Ctrl-O lists it, in folder TXT.')) wrong('the page said ' + await said());
    await until('the list', list); if (!(await screen()).includes('MINE.CSV')) await key('Control+o');
    await until('the new file', s => s.includes('MINE.CSV')); await choose('MINE.CSV'); await until('42 and 8', s => / 42$/.test(cell(s, 2)) && / 8$/.test(cell(s, 3)));
    for (const [how, device] of [['upright', devices['iPhone 13']], ['sideways', devices['iPhone 13 landscape']]]) {
      const phone = await (await browser.newContext({ ...device })).newPage();
      phone.on('pageerror', e => errors.push(e.message));
      await phone.goto(PAGE); await phone.waitForTimeout(1000);
      await phone.evaluate(() => document.body.classList.add('menu')); await toggles(27, 'Spreadsheet', phone); await phone.evaluate(() => document.body.classList.remove('menu'));
      const text = () => phone.evaluate(() => [...document.querySelectorAll('#screen div')].map(d => d.textContent.trimEnd()).join('\n').trimEnd());
      const sees = async (what, test) => { for (let i = 0; i < 80; i++) { if (test(await text())) return; await phone.waitForTimeout(100); } wrong(`a phone held ${how} never showed ${what}:\n${await text()}`); };
      const button = label => phone.locator('#touch, #keys, #left, #right').locator(`button:visible:text-is("${label}")`).first();
      const tap = async label => { await button(label).tap(); await phone.waitForTimeout(150); };
      await sees('the list', list); for (let i = downs(await text(), 'BUDGET.CSV'); i > 0; i--) await tap('↓');
      await tap('⏎'); await sees('the budget', s => /\$2,314.40/.test(cell(s, 11)));
      const [wide, high] = await phone.evaluate(() => [innerWidth, innerHeight]);
      for (const b of ['Save', 'Mark', 'Cut', 'Copy', 'Find', 'Paste', 'Home', 'End', 'PgUp', 'PgDn', 'Del', 'Undo', '←', '→', '↑', '↓', '⏎', 'Esc']) {
        const box = await button(b).boundingBox();
        if (!box || box.x < 0 || box.y < 0 || box.x + box.width > wide + 1 || box.y + box.height > high + 1) wrong(`a phone held ${how}: the button ${b} is at ${JSON.stringify(box)}, and the phone is ${wide} by ${high}`);
      }
      await tap('→'); await tap('↓'); await phone.locator('#kbd').pressSequentially('$1000.00'); await tap('⏎'); await sees('a new sum', s => /\$2,115.00/.test(cell(s, 11)));
      await tap('Undo'); await sees('the old one', s => /\$2,365.00/.test(cell(s, 11))); await tap('Esc'); await sees('the menus', s => /^ File +Edit +Search +Table/.test(s)); await tap('Esc'); await sees('no menu', s => !/^ File +Edit/.test(s));
      if (process.env.SHOTS) await phone.screenshot({ path: path.join(process.env.SHOTS, `sheet-${how}.png`) });
      await phone.context().close();
    }
    console.log('the spreadsheet: a budget opened, changed, taken back, copied into and saved, a file from the PC with formulas, and a phone upright and sideways');
  };
  // 28
  const calc = async () => {
    await page.goto(PAGE); await page.evaluate(() => localStorage.clear()); await page.reload(); await page.waitForTimeout(1200); await toggles(28, 'Calculator');
    await until('its buttons', s => s.startsWith(' CALCULATOR   DEG   NORM') && s.includes('sin s'));
    if (!(await said()).startsWith('The calculator.')) wrong('the line under the screen is ' + await said());
    const value = (s, row = 6) => (s.split('\n')[row] || '').slice(42).trim(), is = (want, row) => until(want, s => value(s, row) === want, 10000);
    // where a button stands: its column and its row, as the screen has them
    const click = async (c, r, p = page) => { const b = await p.locator('#screen').boundingBox(); const x = b.x + (c + .5) * b.width / 80, y = b.y + (r + .5) * b.height / 24; await (p === page ? p.mouse.click(x, y) : p.touchscreen.tap(x, y)); await p.waitForTimeout(120); };
    await page.keyboard.type('2*(3+4)'); await page.keyboard.press('Enter'); await is('14');
    await click(46, 10); await click(53, 13); await click(67, 10); await click(46, 16); await click(70, 22); await is('75');      // 7 5 / 1 =
    await click(10, 10); await click(46, 19); await click(67, 19); await click(53, 16); await click(70, 22); await is('0.0348994967025');      // sin 0 + 2 =
    await click(10, 9); await click(53, 19); await click(53, 13); await click(74, 19); await is('30');                                          // (the name above sin:) asin . 5 )
    await click(74, 10); await click(74, 10); await click(53, 16); await click(53, 16); await click(74, 13); await is('2');                     // CLR CLR 2 2 <--
    await click(3, 22); await until('M', s => /^ CALCULATOR   DEG   NORM   M/.test(s)); await click(44, 2); await click(43, 11); await is('2');  // STO. And where no button is, nothing happens
    if (process.env.SHOTS) await page.screenshot({ path: path.join(process.env.SHOTS, 'calc.png') });
    const labels = await page.evaluate(() => [...document.querySelectorAll('#prog optgroup')].map(g => g.label).join());
    if (labels !== 'With parentheses,RPN,Whole numbers') wrong('its list is ' + labels);
    for (const [name, answer, row, top] of [['The lottery', '13983816', 6, 'DEG'], ['Two resistors side by side', '149.855072464', 5, 'RPN'], ['Where is ROM bank 28 in the flash?', '0007 0000', 3, 'PRO']]) {
      await page.selectOption('#prog', { label: name }); await until(name, s => value(s, row).endsWith(answer) && s.split('\n')[0].includes(top), 20000);
      if (!(await said()).includes(answer)) wrong('the page said ' + await said());
    }
    await page.click('#reset'); await until('PRO after a RESET, and M', s => s.includes('PRO   32 BITS') && / M +0000 0002 /.test(s.split('\n')[2]), 10000);
    for (const [how, device] of [['upright', devices['iPhone 13']], ['sideways', devices['iPhone 13 landscape']]]) {
      const phone = await (await browser.newContext({ ...device })).newPage();
      phone.on('pageerror', e => errors.push(e.message));
      await phone.goto(PAGE); await phone.waitForTimeout(1000);
      await phone.evaluate(() => document.body.classList.add('menu')); await toggles(16, 'Zork and others', phone); await toggles(28, 'Calculator', phone);      // (+4 and +8 first would come by the KIM-1, whose panel is where the toggles are)
      await phone.evaluate(() => document.body.classList.remove('menu'));
      const text = () => phone.evaluate(() => [...document.querySelectorAll('#screen div')].map(d => d.textContent.trimEnd()).join('\n').trimEnd());
      const sees = async (what, test) => { for (let i = 0; i < 80; i++) { if (test(await text())) return; await phone.waitForTimeout(100); } wrong(`a phone held ${how} never showed ${what}:\n${await text()}`); };
      const button = label => phone.locator('#touch, #keys, #left, #right').locator(`button:visible:text-is("${label}")`).first();
      await sees('its buttons', s => s.includes('sin s'));
      const [wide, high] = await phone.evaluate(() => [innerWidth, innerHeight]);
      for (const b of ['7', '8', '9', '/', '4', '5', '6', '*', '1', '2', '3', '-', '0', '.', 'e', '+', 'Esc', '(', ')', 'sin', 'cos', '√', '^', '±']) {
        const box = await button(b).boundingBox();
        if (!box || box.x < 0 || box.y < 0 || box.x + box.width > wide + 1 || box.y + box.height > high + 1) wrong(`a phone held ${how}: the button ${b} is at ${JSON.stringify(box)}, and the phone is ${wide} by ${high}`);
      }
      for (const b of ['1', '2', '*', '3', '⏎']) { await button(b).tap(); await phone.waitForTimeout(150); }
      await sees('36', s => value(s) === '36');
      await click(3, 13, phone); await click(46, 10, phone); await click(70, 22, phone); await sees('the root of 7', s => value(s) === '2.64575131106');
      if (process.env.SHOTS) await phone.screenshot({ path: path.join(process.env.SHOTS, `calc-${how}.png`) });
      await phone.context().close();
    }
    console.log('the calculator: a sum, its buttons clicked, an example of each layout, RESET, and a phone upright and sideways');
  };
  if (process.argv.includes('--calc')) { await calc(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (everyPart && has('calc')) await calc();
  if (everyPart && has('prolog')) await prolog();
  if (everyPart) { await howto(); await howtoComputers(); }
  if (everyPart && has('smalltalk')) await smalltalk();
  const files = async () => {   // the file manager: the arrows, a menu, a folder, and a file that is deleted. The rest is in tools/test_files.py
    const key = async (k, text) => { await page.keyboard.press(k); await shows(text); await page.waitForTimeout(150); };
    await toggles(24, 'Files'); await shows('VMH11 FILES    Texts and others'); await shows('Esc menu  R receive');
    await key('Escape', 'Go to folder'); await key('g', 'Zork and others'); await key('a', 'FILES    Apple 1');
    await shows('BASIC.A1'); await key('End', 'Esc menu'); await key('Home', '> ');
    const all = (await screen()).match(/ (\d+) of 255 files/)[1];
    await page.keyboard.press('Delete'); await until('the question', s => /Delete: \S+\.A1/.test(s));
    await key('Escape', 'Esc menu'); await shows(`${all} of 255 files`);
    await page.keyboard.press('Delete'); await until('the question', s => /Delete: \S+\.A1/.test(s));
    await key('Enter', `${all - 1} of 255 files`); await shows('Done');
    await key('Tab', 'CHIP-8 games'); await key('x', 'FILES    ZX81');
    const wide = await page.evaluate(() => [...document.querySelectorAll('#pl button, #pr button')].map(b => b.textContent).join(' '));
    if (wide !== 'Home PgUp End PgDn Del') wrong('the buttons for the file manager are ' + wide);
    console.log('the file manager: its menus, the folder A1, a file is deleted, and the buttons for a phone');
  };
  // 11. The Apple 1, the file manager and the benchmarks
  const apple1 = async () => {
    await six('1');
    await until('the monitor', s => s.endsWith('\\'));
    await page.selectOption('#prog', { label: 'The monitor: look, store and run' });
    await until('the A', s => /0300: A9A$/.test(s));
    await page.selectOption('#prog', { label: 'Microsoft BASIC: a sine wave' });
    await until('the sine wave', s => (s.match(/^ +\*$/gm) || []).length > 15 && s.endsWith('OK'));
    await page.selectOption('#prog', { label: 'Microchess' });
    await until('the board', s => /00 01 02 03 04 05 06 07/.test(s) && !s.includes('CHESS?'));
    await page.waitForTimeout(500); const board = await screen(); await page.keyboard.press('p');
    await until('its first move, out of the opening book', s => s !== board && s.trim().endsWith('?'), 30000);
    let label = await page.evaluate(() => [...document.querySelectorAll('#prog option')].map(o => o.textContent).find(t => t.startsWith('SIEVE')));
    await page.selectOption('#prog', { label });
    await until('the question', s => s.endsWith('Iterations?')); await page.waitForTimeout(300); await type('1'); await shows('1 iterations');
    await files();
    await toggles(25, 'Benchmarks'); await until('its prompt', s => s.endsWith('>'));
    await page.selectOption('#prog', { label: "BYTE's sieve, ten times" }); await shows('1899 primes DONE');
    if (!await saidSoon(t => /^BYTE's sieve, ten times: 0\.8\d seconds/.test(t))) wrong('the sieve was not timed: ' + await said());
    await toggles(23, 'empty'); await cpm();
    console.log('the Apple 1: its monitor, Microsoft BASIC off the card and a B8Script program typed in, all from the menu; the file manager lists the card; ROM bank 23 is empty');
  };
  if (process.argv.includes('--apple1')) { await page.goto(PAGE); await page.waitForTimeout(1200); await apple1(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (process.argv.includes('--files')) { await files(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (process.argv.includes('--term')) { await term(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (process.argv.includes('--sheet')) { await sheet(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (everyPart && has('sheet')) await sheet();
  if (everyPart && has('term')) await term();
  if (process.argv.includes('--edit')) { await edit(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (everyPart && has('edit')) await edit();
  if (process.argv.includes('--mine')) { await mine(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (everyPart && has('flex')) await mine();
  if (process.argv.includes('--flex')) { await flex(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (everyPart && has('flex')) await flex();
  if ((everyPart || process.argv.includes('--pascal')) && has('pascal')) await pascal();
  if (process.argv.includes('--pascal')) { await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  if (has('test')) await testRom();
  if (process.argv.includes('--test')) { await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }

  // 12
  const z80 = async () => {
    await page.goto(PAGE); await page.evaluate(() => localStorage.clear()); await page.reload(); await page.waitForTimeout(1200);
    const options = () => page.evaluate(() => [...document.querySelectorAll('#prog option')].map(o => o.textContent));
    const pick = async start => {
      const label = (await options()).find(t => t.startsWith(start)) || wrong(`the menu has no ${start}: ${await options()}`);
      await page.selectOption('#prog', { label });
      return label;
    };
    await toggles(9, 'CP/M on a Z80'); await until('A>', s => s.endsWith('A>'));
    if (!(await said()).startsWith('CP/M 2.2 is ready, on a Z80')) wrong('the line under the screen is ' + await said());
    await pick('BBC BASIC'); await shows('(C) Copyright R.T.Russell');
    await type('PRINT SQR(2)'); await shows('1.41421356'); await type('*BYE'); await prompt();
    if (!(await pick('SIEVE')).includes('(D:B8SZ SIEVE.B8S)')) wrong('the menu does not run B8Script programs with B8SZ');
    await until('the question', s => s.endsWith('Iterations?')); await page.waitForTimeout(300); await type('1'); await shows('1 iterations');
    await page.click('#reset'); await until('A>', s => s.endsWith('A>'));
    const lite = (await options()).findIndex(t => t.startsWith('WUMPUS') && t.includes('D1:LITE'));
    await page.selectOption('#prog', { index: lite }); await shows('HUNT THE WUMPUS\n\nInstructions?');
    await page.click('#reset'); await until('A>', s => s.endsWith('A>'));
    await type('D:'); await until('D>', s => s.endsWith('D>')); await type('USER 1'); await page.waitForTimeout(600);      // (and from another user area)
    await pick('STAT'); await until('STAT on drive A:', s => /Bytes Remaining On A: .*\n\nA>$/.test(s));
    const own = path.resolve(__dirname, '..', 'banks', 'computers', 'cpm-disk', 'ext', 'turbo');
    if (fs.existsSync(path.join(own, 'TURBO.COM'))) {
      for (const f of ['TURBO.COM', 'TURBO.MSG', 'TURBO.OVR']) {
        await page.setInputFiles('#file', path.join(own, f));
        if (!await saidSoon(t => t.startsWith(f + ' is on drive A:'))) wrong(f + ' did not go on: ' + await said());
        await page.waitForTimeout(800); await prompt();
      }
      await pick('TURBOSET'); await shows('TURBO.COM is set up'); await prompt();
      await type('TURBO'); await shows('Include error messages'); await page.keyboard.type('y');
      await until("Turbo's menu", s => s.includes('Logged drive: A') && s.endsWith('>'));
    } else console.log('(no Turbo Pascal in banks/computers/cpm-disk/ext/turbo/: left out)');
    console.log('the Z80: BBC BASIC, B8SZ and Lite from the menu');
  };
  if (process.argv.includes('--z80')) { await z80(); await browser.close(); if (errors.length) wrong('the page had errors: ' + errors.join('; ')); return; }
  await z80();

  // 1 and 2
  await page.goto(PAGE);
  await page.evaluate(() => localStorage.clear());
  await page.reload();
  await page.waitForTimeout(1200);
  const start = await cpm();
  await type('DIR'); await shows('XSUB     COM');
  await page.selectOption('#prog', { label: 'ASM, LOAD and run HELLO' });
  const hello = await shows('Hello from VMH11', 120000);
  console.log(`CP/M starts ${(start / 1000).toFixed(1)} s after the toggle, and "ASM, LOAD and run HELLO" from the menu takes ${(hello / 1000).toFixed(1)} s`);

  // 3
  await prompt(); await page.waitForTimeout(300);     // (the page types Ctrl-C only when CP/M waits for a key, and that is a moment after its A>)
  fs.writeFileSync(path.join(TMP, 'TEST.TXT'), 'one\ntwo\nthree\n');
  await page.setInputFiles('#cardfile', path.join(TMP, 'TEST.TXT'));
  await until('Ctrl-C, typed by the page', s => /\^C\nA>$/.test(s));
  if (!(await said()).startsWith('TEST.TXT is on drive A:')) wrong('the file did not go on: ' + await said());
  await type('TYPE TEST.TXT'); await shows('three');
  await type('PIP NEW.TXT=TEST.TXT'); await until('PIP to end', s => s.endsWith('PIP NEW.TXT=TEST.TXT\n\nA>'));
  await page.waitForTimeout(1000);                    // the list by the card follows half a second after the machine's last write

  // 4
  if (!(await listed()).some(f => f.startsWith('NEW.TXT'))) wrong('the list by the card has no NEW.TXT: ' + await listed());
  await page.selectOption('#cardfiles', 'NEW.TXT');
  let [name, data] = await saved(() => page.click('#cardget'));
  if (name !== 'NEW.TXT' || data.toString() !== 'one\r\ntwo\r\nthree\r\n') wrong('NEW.TXT came off wrong: ' + JSON.stringify(data.toString()));
  await page.selectOption('#cardfiles', 'PIP.COM');
  [name, data] = await saved(() => page.click('#cardget'));
  if (name !== 'PIP.COM' || !data.equals(fs.readFileSync(path.resolve(__dirname, '..', 'banks', 'computers', 'cpm-disk', 'PIP.COM')))) wrong('PIP.COM came off wrong');
  [name, data] = await saved(() => page.click('#cardsave'));
  if (name !== 'DRIVE-A.IMG' || data[0] !== 0xC3 || data.length > 1 << 20) wrong(`the image of drive A: is ${name}, ${data.length} bytes`);
  const drive = data.length;
  await page.selectOption('#cardwhere', 'all');
  [name, data] = await saved(() => page.click('#cardsave'));
  const whole = path.join(TMP, name), tool = (...a) => require('child_process').execFileSync('python3', [path.resolve(__dirname, 'card.py'), ...a], { encoding: 'utf8' });
  if (name !== 'CARD.IMG.gz') wrong('the whole card came as ' + name);
  const says = tool('list', whole);
  for (const what of ['A:NEW.TXT', 'Z/ZORK1.Z3', 'CH8/CHIP8.TXT', 'A1/BASIC.A1', 'E: F: G: H: I: J: K: L: M: N: O: P: nothing on them']) if (!says.includes(what)) wrong(`tools/card.py finds no ${what} on the page's card:\n${says}`);
  tool('add', whole, 'P:', path.join(TMP, 'TEST.TXT')); tool('add', whole, 'CH8/', path.join(TMP, 'TEST.TXT'));      // and it comes back with two files more
  await page.setInputFiles('#cardimg', whole);
  if (!await saidSoon(t => /^CARD\.IMG\.gz is the card now: \d+ files\.$/.test(t), 60000)) wrong('the whole card came back, and the page said ' + await said());
  await page.selectOption('#cardwhere', 'd15'); if (!(await listed()).some(f => f.startsWith('TEST.TXT'))) wrong('drive P: has ' + await listed());
  await page.selectOption('#cardwhere', 'CH8'); if (!(await listed()).some(f => f.startsWith('TEST.TXT'))) wrong('CHIP-8\'s folder has ' + await listed());
  await page.selectOption('#cardwhere', 'd0');
  console.log(`a file goes on to drive A: and CP/M types it; a text and PIP.COM come off byte for byte; the drive's image is ${drive.toLocaleString('en')} bytes, and the whole card goes to tools/card.py and back, ${(data.length / 1048576).toFixed(1)} MB packed`);

  // 5
  await toggles(1, 'BASIC'); await page.waitForTimeout(1500);
  if (await page.inputValue('#cardwhere') !== 'BAS') wrong('in BASIC the list by the card is not of its folder');
  await type('10 PRINT "KEPT"'); await type('SAVE "T"'); await page.waitForTimeout(2500);
  await toggles(9, 'CP/M on a Z80');
  await until('CP/M again', s => /CP\/M 2\.2 on VMH11\n\nA>$/.test(s));
  await type('DIR NEW.*'); await shows('A: NEW      TXT');
  await toggles(1, 'BASIC'); await page.waitForTimeout(1500);
  await type('LOAD "T"'); await page.waitForTimeout(2500); await type('RUN'); await until('KEPT', s => s.endsWith('RUN\nKEPT\nOK'));
  console.log('BASIC saves a program, CP/M is visited, and BASIC loads and runs it again');

  // 6
  if (has('lisp')) {
  await toggles(4, 'Lisp');
  const lisp = await until('Lisp\'s prompt', s => /VMH11 Lisp +Esc: how this works\n>$/.test(s));
  if ((await page.evaluate(() => [...document.querySelectorAll('#prog optgroup')].map(g => g.label))).join() !== 'Lisp programs') wrong('the menu is not Lisp\'s');
  await page.selectOption('#prog', { label: 'HANOI — the Towers of Hanoi' });
  const hanoi = await until('HANOI to run', s => s.endsWith('Move disc 1 from a to c\ndone\n>'), 120000);
  await type('(define (sq x) (* x x))'); await until('sq', s => s.endsWith('sq\n>'));
  [name, data] = await saved(() => page.click('#save'));
  if (name !== 'HANOI.LSP' || !data.toString().includes('(define (sq x) (* x x))\r\n') || !data.toString().startsWith('(define (hanoi n) (move n \'a \'c \'b))'))
    wrong(`Save in Lisp gave ${name}: ${JSON.stringify(data.toString().slice(0, 200))}`);
  await page.waitForTimeout(1000);
  if (!(await listed()).some(f => f.startsWith('HANOI.LSP'))) wrong('the list by the card has no HANOI.LSP: ' + await listed());
  await toggles(0, 'B8Script'); await page.waitForTimeout(500);   // (a file brings Lisp back)
  fs.writeFileSync(path.join(TMP, 'CUBE.LSP'), '; a file from a PC\n(define (cube x)\n  (* x (* x x)))\n(cube 7)\n');
  await page.setInputFiles('#file', path.join(TMP, 'CUBE.LSP'));
  await until('CUBE.LSP to run', s => s.endsWith('(cube 7)\n343\n>'), 60000);
  if (await page.textContent('#bank') !== 'ROM bank 4: Lisp') wrong('a .LSP file did not choose Lisp');
  await type('(load "hanoi")'); await until('the load', s => s.endsWith('(load "hanoi")\n>'));
  await type('(sq 12)'); await until('144', s => s.endsWith('(sq 12)\n144\n>'));
  console.log(`Lisp starts ${(lisp / 1000).toFixed(1)} s after the toggle, HANOI from the menu runs after ${(hanoi / 1000).toFixed(1)} s, Save brings back what is defined, and a .LSP file runs`);
  }

  // 7
  await page.reload(); await page.waitForTimeout(1200);
  await cpm();
  await type('DIR NEW.*'); await shows('A: NEW      TXT');
  await page.selectOption('#cardwhere', 'BAS');
  if (!(await listed()).some(f => f.startsWith('T.BAS'))) wrong('BASIC\'s file is gone after the page was opened again: ' + await listed());
  console.log('the page opened again has the card as it was left: CP/M\'s new file and BASIC\'s');

  if (process.argv.includes('--trek')) {
    await toggles(0, 'B8Script'); await cpm();
    const from = Date.now();
    await page.selectOption('#prog', { label: 'TREK — a small Star Trek, in Tiny BASIC (D:B8SZ BASIC.B8S TREK.BAS)' });
    await until('the game', s => /MAKING A GALAXY\n(.*\n)+1 WARP {2}2 PHASERS {2}3 MAP\n\?$/.test(s), 600000);
    console.log(`TREK.BAS is read into Tiny BASIC from the menu and runs: ${Math.round((Date.now() - from) / 1000)} s`);
  }
  // 11
  await apple1();

  // 8
  if (has('zork')) {
  const menu = () => page.evaluate(() => [...document.querySelectorAll('#prog option')].map(o => o.textContent));
  const turn = async (line, want) => {
    await type(line);
    await until(`"${want}" after "${line}"`, s => s.endsWith('>') && s.slice(s.lastIndexOf('>' + line)).includes(want));
  };
  await toggles(16, 'Zork and others');
  const stories = ['Zork I — The Great Underground Empire (ZORK1.Z3)', 'Zork II — The Wizard of Frobozz (ZORK2.Z3)', 'Zork III — The Dungeon Master (ZORK3.Z3)',
    'Adventure — the Colossal Cave, the first one of all (ADVENT.Z5)', 'Tristam Island — cast away in the Atlantic (TRISTAM.Z3)', 'The Ghosts of Blackwood Manor — a horror story (GHOSTS.Z5)',
    'Vanyar — a diamond, a dragon and a wizard (VANYAR.Z5)', 'The Library of Horror — short, to begin with (HORROR.Z3)'];
  if ((await menu()).join() !== ['Zork: pick a story…', ...stories].join()) wrong('Zork\'s list is ' + await menu());
  await shows('Which?');
  let from = Date.now();
  await page.selectOption('#prog', { label: stories[0] });
  await until('the white house', s => s.includes('West of House\nYou are standing in an open field west of a white house') && s.endsWith('>'));
  const house = Date.now() - from;
  await until('the status line', s => /^ West of House +Score: 0 +Moves: 0$/.test(s.split('\n')[0]));      // (it is drawn after the prompt)
  for (const [line, want] of [['open mailbox', 'reveals a leaflet'], ['read leaflet', 'WELCOME TO ZORK'], ['drop leaflet', 'Dropped'], ['north', 'North of House'],
    ['east', 'Behind House'], ['open window', 'With great effort'], ['enter', 'Kitchen'], ['take all', 'brown sack: Taken'], ['west', 'Living Room'], ['take lamp', 'Taken']])
    await turn(line, want);
  await turn('inventory', 'A brass lantern');
  const carried = (await screen()).slice((await screen()).lastIndexOf('You are carrying'));
  await type('save'); await shows('File:'); await type('page'); await until('the game saved', s => s.endsWith('Ok.\n\n>'));
  await page.waitForTimeout(1000);
  await page.selectOption('#cardwhere', 'Z');
  if (!(await listed()).some(f => f.startsWith('page.SAV  12,288'))) wrong('the list by the card has no saved game: ' + await listed());
  await page.reload(); await page.waitForTimeout(1200);
  await toggles(16, 'Zork and others'); await shows('Which?');
  await page.selectOption('#prog', { label: stories[0] });
  await until('the white house again', s => s.includes('West of House') && s.endsWith('>'));
  await type('restore'); await shows('File:'); await type('page'); await until('the game restored', s => s.endsWith('Ok.\n\n>'));
  await turn('inventory', 'A brass lantern');
  if ((await screen()).slice((await screen()).lastIndexOf('You are carrying')) !== carried) wrong('after the page was opened again and the game restored, what is carried is not the same');
  await turn('move rug', 'trap door'); await turn('open trap door', 'rickety staircase');
  await until('the status line', s => /^ Living Room +Score: 10 +Moves: 1[0-9]$/.test(s.split('\n')[0]));
  await page.selectOption('#cardfiles', 'page.SAV');
  [name, data] = await saved(() => page.click('#cardget'));
  if (name !== 'page.SAV' || data.length !== 12288) wrong(`the saved game came off as ${name}, ${data.length} bytes`);
  console.log(`Zork: the white house ${(house / 1000).toFixed(1)} s after Zork I is picked; ten moves, a save, the page opened again, a restore, and on. The saved game comes off as a file of ${data.length.toLocaleString('en')} bytes`);
  const test = path.resolve(__dirname, '..', 'banks', 'games', 'zork', 'stories', 'test', 'TEST.Z3');
  fs.copyFileSync(test, path.join(TMP, 'my story.z3'));
  await page.setInputFiles('#file', path.join(TMP, 'my story.z3'));
  await shows('TEST: every instruction of version 3');
  if (!(await menu()).includes('MYSTORY.Z3') || !(await listed()).some(f => f.startsWith('MYSTORY.Z3'))) wrong('the story that was opened is not on the card: ' + await listed());
  fs.writeFileSync(path.join(TMP, 'LETTER.Z3'), 'Dear Robb,\n'.repeat(40));
  await page.setInputFiles('#file', path.join(TMP, 'LETTER.Z3'));
  if (!await saidSoon(t => t.startsWith('LETTER.Z3 is not a story that Zork\'s ROM can play: it does not start as a story file does'))) wrong('a text was not told that it is no story: ' + await said());
  fs.writeFileSync(path.join(TMP, 'CURSES.Z6'), Buffer.concat([Buffer.from([6]), Buffer.alloc(3000, 1)]));
  await page.setInputFiles('#file', path.join(TMP, 'CURSES.Z6'));
  if (!await saidSoon(t => t.includes('it is a version 6 story, and this ROM plays versions 3, 5 and 8'))) wrong('a version 6 story was not told so: ' + await said());
  if ((await listed()).some(f => /LETTER\.Z3|CURSES/.test(f))) wrong('a file that is no story went on the card: ' + await listed());
  await page.setInputFiles('#file', path.resolve(__dirname, '..', 'banks', 'games', 'zork', 'stories', 'test', 'czech', 'czech.z5'));
  await shows('[MORE]');                              // (it is longer than the screen)
  for (let i = 0; i < 20 && !/Failed: 0,/.test(await screen()); i++) { if ((await screen()).endsWith('[MORE]')) await page.keyboard.press('Space'); await page.waitForTimeout(500); }
  if (!/Passed: 406, Failed: 0,/.test(await screen())) wrong('czech.z5 did not end well:\n' + await screen());
  console.log('a story file from the PC goes on the card and starts, of version 3 and of version 5; a text and a version 6 story are told plainly that they will not do');
  }
  await context.close();

  // 10
  for (const [how, device] of [['upright', devices['iPhone 13']], ['sideways', devices['iPhone 13 landscape']]]) {
    const phone = await (await browser.newContext({ ...device })).newPage();
    phone.on('pageerror', e => errors.push(e.message));
    await phone.goto(PAGE); await phone.waitForTimeout(1000);
    const box = sel => phone.evaluate(s => { const r = document.querySelector(s).getBoundingClientRect(); return [r.left, r.top, r.right, r.bottom].map(Math.round); }, sel);
    const header = await box('header'), before = await box('#screen'), wide = await phone.evaluate(() => innerWidth);
    await phone.evaluate(() => document.getElementById('kbd').focus({ preventScroll: true }));
    await phone.waitForTimeout(600);
    const after = await box('#screen');
    if (before[1] < header[3] || before[0] < 0 || before[2] > wide || before.join() !== after.join() || await phone.evaluate(() => scrollY) !== 0)
      wrong(`a phone held ${how}: the title bar ends at ${header[3]}, and the screen is at ${before} and then ${after}`);
    await phone.evaluate(() => document.body.classList.add('menu'));
    await toggles(9, 'CP/M on a Z80', phone); await phone.waitForTimeout(300);
    if (await phone.evaluate(() => document.documentElement.scrollWidth > innerWidth)) wrong(`a phone held ${how}: the menu is wider than the phone`);
    if (!there.includes('zork')) { await phone.context().close(); continue; }
    await toggles(16, 'Zork and others', phone);
    await phone.selectOption('#prog', { index: 1 });
    await phone.evaluate(() => document.body.classList.remove('menu'));
    await phone.waitForTimeout(4000);
    const zorkBefore = await box('#screen');
    await phone.evaluate(() => document.getElementById('kbd').focus({ preventScroll: true }));
    await phone.waitForTimeout(600);
    const zorkAfter = await box('#screen');
    const top = await phone.evaluate(() => document.querySelector('#screen div').textContent);
    if (zorkBefore.join() !== zorkAfter.join() || zorkBefore[1] < header[3] || zorkBefore[0] < 0 || zorkBefore[2] > wide || await phone.evaluate(() => scrollY) !== 0 || !/^ West of House/.test(top))
      wrong(`a phone held ${how}, with Zork: the screen is at ${zorkBefore} and then ${zorkAfter}, and its top line is ${JSON.stringify(top)}`);
    await phone.context().close();
  }
  console.log('a phone, upright and sideways: the screen is under the title bar, and stays where it is when the keyboard\'s box takes the focus' + (there.includes('zork') ? ', with Zork running too' : ''));
  await browser.close();
  if (errors.length) wrong('the page had errors: ' + errors.join('; '));
})().catch(e => { console.error(String(e.message || e)); process.exit(1); });
