#!/usr/bin/env node
/* The relay, simulator/relay.ps1: the page's terminal calls somebody over a real connection, by way of the window that simulator/start.cmd opens.

       NODE_PATH=$(npm root -g) node tools/test_relay.js          (needs node, Playwright, and a PowerShell: pwsh, or what the variable PWSH says)

   It starts simulator/start.ps1 in a folder of its own, with a small Telnet server at 127.0.0.1 to call.
   1. A page calls it, and both can talk. 34,000 bytes come, each of them right. Ctrl-C's byte and $FF go over too. Each side hangs up once. Nobody there: NO ANSWER.
   2. Who may not: a wrong word, a page from a web site even with the right word, something that is no WebSocket, and another computer. */
const fs = require('fs'), os = require('os'), path = require('path'), net = require('net');
const { spawn } = require('child_process');
const { chromium } = require('playwright');
const wrong = what => { throw new Error(what); }, sleep = ms => new Promise(done => setTimeout(done, ms));

(async () => {
  const top = fs.mkdtempSync(path.join(os.tmpdir(), 'vmh11-')), at = path.join(top, 'VMH11', 'simulator');
  fs.mkdirSync(at, { recursive: true });
  for (const f of ['index.html', 'start.ps1', 'relay.ps1']) fs.copyFileSync(path.join(__dirname, '..', 'simulator', f), path.join(at, f));
  const relay = spawn(process.env.PWSH || 'pwsh', ['-NoProfile', '-File', path.join(at, 'start.ps1'), '-OnlyRelay'], { env: { ...process.env, DOTNET_SYSTEM_GLOBALIZATION_INVARIANT: '1' } });
  let log = '';
  for (const s of [relay.stdout, relay.stderr]) s.on('data', d => { log += d; });
  let heard = Buffer.alloc(0), line = null;
  const server = net.createServer(s => { line = s; heard = Buffer.alloc(0); s.on('data', d => { heard = Buffer.concat([heard, d]); }); s.on('error', () => {}); s.write('\x1b[2J\x1b[HWelcome to the test\r\n'); });
  await new Promise(done => server.listen(0, '127.0.0.1', done));
  const port = server.address().port;
  let browser;
  try {
    for (let i = 0; !log.includes('as long as this window'); i++) { if (i > 150) wrong('the relay did not start:\n' + log); await sleep(100); }
    const files = fs.readFileSync(path.join(top, 'VMH11-files', 'files.js'), 'utf8'), [, door, word] = /RELAY = \{port: (\d+), word: '([0-9a-f]{32})'\}/.exec(files);

    // 2. Who may not
    const ask = (path_, more = '', host = '127.0.0.1') => new Promise(done => {
      const s = net.connect(+door, host, () => s.write(`GET ${path_} HTTP/1.1\r\nHost: x\r\nUpgrade: websocket\r\nSec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\n${more}\r\n`));
      let got = ''; s.on('data', d => { got += d; if (got.includes('\r\n\r\n')) s.destroy(); }); s.on('error', () => done('refused')); s.on('close', () => done(got.split('\r\n')[0]));
    });
    const good = `/${word}/127.0.0.1:${port}`;
    for (const [what, answer, want] of [['the right word', await ask(good, 'Origin: null\r\n'), /101/], ['a wrong word', await ask(`/${'0'.repeat(32)}/127.0.0.1:${port}`), /403/], ['no word', await ask('/'), /403/],
      ['a page from a web site', await ask(good, 'Origin: https://example.com\r\n'), /403/], ['a part of the word', await ask(`/${word.slice(1)}/127.0.0.1:${port}`), /403/], ['nobody there', await ask(`/${word}/127.0.0.1:1`, 'Origin: null\r\n'), /502/]])
      if (!want.test(answer)) wrong(`${what}: the relay said ${answer}`);
    const mine = Object.values(os.networkInterfaces()).flat().find(a => a.family === 'IPv4' && !a.internal);
    if (mine && await ask(good, '', mine.address) !== 'refused') wrong(`the relay can be reached at ${mine.address}`);

    // 1. The page
    browser = await chromium.launch();
    const page = await browser.newPage(); page.on('pageerror', e => wrong(e.message));
    await page.goto('file://' + path.join(at, 'index.html')); await sleep(800);
    for (const t of ['sw6', 'sw5', 'sw4', 'sw2']) await page.click('#' + t);
    const screen = () => page.evaluate(() => [...document.querySelectorAll('#screen div')].map(d => d.textContent.trimEnd()).join('\n'));
    const shows = async text => { for (let i = 0; i < 200; i++) { if ((await screen()).includes(text)) return; await sleep(50); } wrong(`the page never showed ${text}:\n${await screen()}\n${log}`); };
    const key = async (...keys) => { for (const k of keys) { await page.keyboard.press(k); await sleep(60); } };
    const dial = async n => { await key('Escape', 'c', 'd'); await page.keyboard.type(`127.0.0.1:${n}`); await key('Enter'); };
    await shows('Eleven Chips'); await dial(port); await shows('Welcome to the test');
    await page.keyboard.type('hello'); await key('Control+c'); for (let i = 0; heard.toString('latin1') !== 'hello\x03' && i < 60; i++) await sleep(50);
    if (heard.toString('latin1') !== 'hello\x03') wrong('the server heard ' + JSON.stringify(heard.toString('latin1')));
    const many = Array.from({ length: 1000 }, (_, i) => `Line ${String(i).padStart(4, '0')} of a long text, and on`).join('\r\n') + '\r\n';        // (and the last of them is right only if all came)
    const from = Date.now(); line.write(many); await shows('Line 0999'); const took = Date.now() - from;
    const rows = (await screen()).split('\n').slice(0, 23); rows.forEach((r, i) => { if (r !== `Line ${String(977 + i).padStart(4, '0')} of a long text, and on`) wrong(`row ${i} is ${r}`); });
    line.write(Buffer.from([255, 255, 65])); await shows('\nA'.slice(1)); line.end('Goodbye'); await shows('The call has ended'); await shows('Goodbye'); await key('Space'); await shows('The phone book');
    await dial(port); await shows('Welcome to the test'); let gone = false; line.on('close', () => { gone = true; });
    await key('Control+]', 'c', 'h'); await shows('The call has ended'); for (let i = 0; !gone && i < 60; i++) await sleep(50); if (!gone) wrong('the server still has the call');
    await dial(1); await shows('NO ANSWER');
    console.log(`the relay: right. ${many.length} bytes came in ${took} ms, and only the page that knows the word gets in`);
  } finally { if (browser) await browser.close(); relay.kill(); server.close(); if (line) line.destroy(); fs.rmSync(top, { recursive: true, force: true }); }
})().catch(e => { console.error(e.message); process.exit(1); });
