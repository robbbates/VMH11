'use strict';
/* The modem on the card with the second UART, as the simulator page plays it, and whom it can call. tools/build_simulator.py puts this file into simulator/index.html, behind
   machine.js, and tools/test_page.js --term calls everybody here.

       Modem       does what Zimodem does on a real ESP32, as far as the terminal in ROM bank 29 asks for it
       Board       a small BBS that is only in this page. All of its words are here
       Linux       a Linux machine that is only in this page: a shell that knows a few commands, and a vi that scrolls a part of its screen, as the real one does

   Real ones are out of reach, for a web page may not open a plain connection. Started by simulator/start.cmd on a PC of your own it can: simulator/relay.ps1. */

// What the IBM PC showed for each code. The page draws by this table too
const PC_LETTERS = ' ☺☻♥♦♣♠•◘○◙♂♀♪♫☼►◄↕‼¶§▬↨↑↓→←∟↔▲▼' + Array.from({ length: 95 }, (_, i) => String.fromCharCode(32 + i)).join('') + '⌂'
  + 'ÇüéâäàåçêëèïîìÄÅÉæÆôöòûùÿÖÜ¢£¥₧ƒáíóúñÑªº¿⌐¬½¼¡«»░▒▓│┤╡╢╖╕╣║╗╝╜╛┐└┴┬├─┼╞╟╚╔╩╦╠═╬╧╨╤╥╙╘╒╓╫╪┘┌█▄▌▐▀αßΓπΣσµτΦΘΩδ∞φε∩≡±≥≤⌠⌡÷≈°∙·√ⁿ²■\u00A0';
const pcBytes = text => Array.from(text, ch => ch.charCodeAt(0) < 128 ? ch.charCodeAt(0) : Math.max(0, PC_LETTERS.indexOf(ch)) || 63);
const utfBytes = text => Array.from(new TextEncoder().encode(text));

// ---------------------------------------------------------------- the modem
class Modem {
  constructor(line) { this.line = line; line.modem = this; this.power(); }
  power() {
    if (this.peer) this.peer.gone();
    this.peer = null;                   // who is called
    this.online = false;                // what comes from the machine goes to them. Otherwise it is a command
    this.echo = true; this.text = ''; this.waits = [];
    this.pluses = 0; this.last = 0; this.line.call = false;
  }
  later(steps, what) { this.waits.push([this.now + steps, what]); }
  tick(steps) {                         // the page calls this some 60 times a second
    this.now = this.line.steps = steps;
    for (const w of this.waits.filter(one => one[0] <= steps)) { this.waits.splice(this.waits.indexOf(w), 1); w[1](); }
    if (this.pluses === 3 && steps - this.last > 0.9 * CLOCK) { this.pluses = 0; this.online = false; this.answer('OK'); }        // a second of silence, +++, and a second of silence
    if (this.peer && this.peer.tick) this.peer.tick(steps);
  }
  answer(text) { this.line.says(pcBytes(`\r\n${text}\r\n`)); }
  hear(b, steps) {
    this.now = steps;
    if (this.line.divisor !== 4) return;                        // (this one always talks at 115,200 baud)
    if (this.online) {
      if (b === 43 && (this.pluses ? this.pluses < 3 : steps - this.last > 0.9 * CLOCK)) this.pluses++; else this.pluses = 0;
      this.last = steps;
      if (this.peer) this.peer.hear(b);
      return;
    }
    if (this.echo) this.line.says([b]);
    if (b === 13) { const text = this.text.trim(); this.text = ''; if (text) this.command(text); }
    else if (b === 8 || b === 127) this.text = this.text.slice(0, -1);
    else if (b >= 32) this.text += String.fromCharCode(b);
  }
  command(text) {
    const call = /^ATD[TP]?"?([^"]+)"?$/i.exec(text), net = /^ATW"([^,"]*),?[^"]*"$/i.exec(text);
    if (call) this.dial(call[1].trim());
    else if (/^AT&G/i.test(text)) this.web(text.replace(/^AT&G"?|"$/gi, '').replace(/^https?:\/\//i, '').toLowerCase());
    else if (/^ATH0?$/i.test(text)) { this.end(false); this.answer('OK'); }
    else if (/^ATO$/i.test(text) && this.peer) { this.online = true; this.answer('CONNECT 115200'); }
    else if (/^ATW$/i.test(text)) this.later(CLOCK, () => this.answer('This page (-40)\r\nA neighbor (-77)*\r\nOK'));
    else if (net) this.answer('OK');
    else if (/^ATI\d*$/i.test(text)) this.answer('This is not a real modem. The page plays it, and it knows some of the commands of Zimodem:\r\n'
      + 'ATD"host:port"  ATH  ATO  ATW  ATI  ATE0  ATE1, and nothing that changes a setting\r\nOK');
    else if (/^AT(&W|[EQVXFBS]\d*(=\d+)?)*$/i.test(text)) { const e = /E([01])/i.exec(text); if (e) this.echo = e[1] === '1'; this.answer('OK'); }
    else this.answer('ERROR');
  }
  // Who is there? The two that are only here, or what this.reach can do, if the page has the relay
  dial(address) {
    this.end(false);
    const host = address.toLowerCase().replace(/:\d+$/, ''), side = {
      says: bytes => { if (this.peer === side.peer) this.line.says(bytes); },
      opened: () => { this.line.call = this.online = true; this.last = this.now; this.answer('CONNECT 115200'); },
      closed: () => { if (this.peer === side.peer) { if (this.line.call) this.end(true); else { this.peer = null; this.answer('NO ANSWER'); } } },
    };
    const Who = { 'bbs.page': Board, 'linux.page': Linux }[host];
    if (Who) this.later(CLOCK / 2, () => { side.peer = this.peer = new Who(side); side.opened(); this.peer.start(); });
    else if (this.reach) side.peer = this.peer = this.reach(address, side);
    else { if (this.refused) this.refused(address); this.later(CLOCK / 2, () => this.answer('NO ANSWER')); }
  }
  web(address) {                        // as Zimodem does it behind ATS45=3: how long it is, the file, and OK
    const file = WEB[address];
    if (!file && this.refused) this.refused(address);
    this.later(CLOCK / 2, () => { if (file) this.line.says(pcBytes(`[ 0 ${file.length} ]\r\n${file}\r\n\r\nOK\r\n`)); else this.answer('\r\nERROR'); });
  }
  end(words) {
    if (this.peer) { const p = this.peer; this.peer = null; p.gone(); }
    this.line.call = this.online = false; this.pluses = 0;
    if (words) this.answer('NO CARRIER');
  }
}

// ---------------------------------------------------------------- what both of the others need: a Telnet connection, and a line that is typed
class Peer {
  constructor(side) { this.side = side; this.iac = 0; this.line = ''; this.ask = null; }
  gone() {}
  start() {
    this.side.says([255, 251, 1, 255, 251, 3, 255, 253, 24, 255, 253, 31]);      // Telnet: I WILL echo, I WILL not wait my turn. DO tell me what kind of terminal you are, and its size
    this.begin();
  }
  hear(b) {                             // without Telnet's own words
    if (this.iac === 0 && b === 255) { this.iac = 1; return; }
    if (this.iac === 1) { this.iac = b === 250 ? 3 : b >= 251 && b < 255 ? 2 : 0; if (b !== 255) return; }
    else if (this.iac === 2) { this.iac = 0; return; }
    else if (this.iac === 3) { if (b === 255) this.iac = 4; return; }
    else if (this.iac === 4) { this.iac = b === 240 ? 0 : 3; return; }
    this.key(b);
  }
  say(text) { this.side.says(this.bytes(text)); }
  // Ask for a line: it is typed with an echo, and then it goes to then()
  question(text, then, hidden) { this.say(text); this.line = ''; this.ask = then; this.hidden = hidden; }
  key(b) {
    if (this.sends) { this.sends.key(b); return; }
    if (!this.ask) { this.pressed(b); return; }
    if (b === 13) { const then = this.ask; this.ask = null; this.say('\r\n'); then(this.line); }
    else if (b === 8 || b === 127) { if (this.line) { this.line = this.line.slice(0, -1); if (!this.hidden) this.say('\b \b'); } }
    else if (b === 3 || b === 4) this.broken(b);
    else if (b >= 32 && this.line.length < 60) { this.line += String.fromCharCode(b); if (!this.hidden) this.side.says([b]); }
  }
  broken() {}
  leave(text) { this.say(text); this.side.closed(); }
}

// A file goes to the caller by YMODEM, or by XMODEM, as banks/shared/xmodem.asm says what those are. The caller begins. then(true) if it has it
class Sender {
  constructor(peer, name, file, ymodem, then) {
    Object.assign(this, { peer, file, then, n: 1, at: 0, state: 'data', left: 10 });
    if (ymodem) { this.state = 'name'; this.head = [...pcBytes(name), 0, ...pcBytes(String(file.length))]; }
    this.ymodem = ymodem; peer.sends = this;
  }
  block(n, data, size) {
    const full = [...data, ...Array(size - data.length).fill(n || !this.ymodem ? 26 : 0)];
    let crc = 0;
    for (const b of full) { crc ^= b << 8; for (let i = 0; i < 8; i++) crc = (crc & 0x8000 ? crc << 1 ^ 0x1021 : crc << 1) & 0xFFFF; }
    this.peer.side.says([size > 128 ? 2 : 1, n & 255, ~n & 255, ...full, crc >> 8, crc & 255].flatMap(b => b === 255 ? [255, 255] : [b]));      // (Telnet: $FF twice)
  }
  send() {
    if (this.state === 'name') this.block(0, this.head, 128);
    else if (this.state === 'last') this.block(0, [], 128);
    else if (this.at >= this.file.length) { this.state = 'end'; this.peer.side.says([4]); }
    else { this.size = this.ymodem && this.file.length - this.at >= 1024 ? 1024 : 128; this.block(this.n, this.file.slice(this.at, this.at + this.size), this.size); }
    this.waits = true;
  }
  over(good) { this.peer.sends = null; this.then(good); }
  key(b) {
    if (b === 24) { this.over(false); return; }                                 // CAN, which is Ctrl-X too
    if (!this.waits) { if (b === 67) this.send(); return; }                     // C: begin, or go on with the next part
    if (b === 21 || b === 67 && this.state === 'data' && this.n === 1) { if (--this.left) this.send(); else this.over(false); return; }
    if (b !== 6) return;
    this.left = 10; this.waits = false;
    if (this.state === 'name') this.state = 'data';                             // (and now the caller says C once more)
    else if (this.state === 'end') { if (this.ymodem) this.state = 'last'; else this.over(true); }
    else if (this.state === 'last') this.over(true);
    else { this.at += this.size; this.n++; this.send(); }
  }
}

// ---------------------------------------------------------------- the BBS
const at = (r, c) => `\x1b[${r};${c}H`, look = (...n) => `\x1b[${n.join(';')}m`;
class Board extends Peer {
  constructor(side) { super(side); this.bytes = pcBytes; this.then = null; }
  begin() {
    // Eleven chips, each four rows high: five above, and six below. The eight GALs are green
    const chips = ['ROM', 'PCH', 'PCL', 'SEQ', 'CTL', 'RAM', 'MARH', 'MARL', 'UART', 'ALUH', 'ALUL'], ink = { RAM: 36, ROM: 33, UART: 35 };
    let s = look(0) + '\x1b[2J' + at(1, 1) + look(0, 34) + '░▒▓' + look(1, 37, 44) + ' ELEVEN CHIPS BBS '.padStart(46, ' ').padEnd(74, ' ') + look(0, 34) + '▓▒░';
    chips.forEach((name, i) => {
      const r = i < 5 ? 3 : 8, c = i < 5 ? 12 + i * 12 : 6 + (i - 5) * 12;
      s += look(0, 37) + at(r, c) + '┌┴┴┴┴┴┴┐' + at(r + 1, c) + '│' + look(1, ink[name] || 32) + name.padStart(5).padEnd(6) + look(0, 37) + '│' + at(r + 2, c) + '│·     │' + at(r + 3, c) + '└┬┬┬┬┬┬┘';
    });
    s += at(13, 1) + look(0, 34) + '─'.repeat(80) + at(14, 5) + look(1, 33) + 'This BBS is only in this web page,' + look(0) + ' and nobody else can call it.'
      + at(15, 5) + 'But its letters come to VMH11 as those of a real one would: one by one, at'
      + at(16, 5) + '115,200 baud, through a second UART, with the boxes and colors of 1987.' + at(18, 5);
    this.question(s + 'Your name, or only Enter: ' + look(1, 36), name => {
      this.name = name.trim() || 'Somebody';
      this.say(look(0) + `\r\n    Welcome, ${this.name}. You are caller number 11, as everybody is.\r\n`);
      this.more(() => this.menu());
    });
  }
  more(then) { this.say(look(0) + '\r\n    ' + look(0, 30, 47) + ' A key goes on ' + look(0) + ' '); this.then = then; }
  choose(keys) { this.then = b => { const k = String.fromCharCode(b).toUpperCase(); if (k in keys) { this.say(k + '\r\n'); keys[k](); } else this.then = this.same; }; this.same = this.then; }
  pressed(b) { const then = this.then; this.then = null; if (then) then(b); }
  title(text) { return look(0) + '\x1b[2J' + at(1, 1) + look(1, 37, 44) + ('  ' + text).padEnd(80) + look(0) + '\r\n\n'; }
  menu() {
    const line = (k, what) => `    ${look(0, 36)}[${look(1, 33)}${k}${look(0, 36)}]${look(0)} ${what}\r\n`;
    this.say(this.title('ELEVEN CHIPS BBS') + line('M', 'Messages') + line('F', 'Files') + line('C', 'Colors and letters') + line('E', 'Eleven, a game') + line('G', 'Goodbye') + `\r\n    ${this.name}? `);
    this.choose({ M: () => this.messages(0), F: () => this.list(), C: () => this.colors(), E: () => this.eleven(), G: () => this.leave(look(0) + '\r\n    Goodbye, and thank you for calling.\r\n') });
  }
  messages(n) {
    const [title, ...words] = MESSAGES[n];
    this.say(this.title('MESSAGES') + `    Number ${n + 1} of ${MESSAGES.length}\r\n    From:   the page\r\n    About:  ${look(1, 33)}${title}${look(0)}\r\n    ${look(0, 34)}${'─'.repeat(70)}${look(0)}\r\n`
      + words.map(w => `    ${w}\r\n`).join('') + `\r\n    [N] the next   [Q] back to the menu: `);
    this.choose({ N: () => this.messages((n + 1) % MESSAGES.length), Q: () => this.menu() });
  }
  list() {
    this.say(this.title('FILES') + `    ${look(1, 33)}ELEVEN.BAS${look(0)}   ${String(ELEVEN.length).padStart(4)} bytes   The game of this BBS, for BASIC in ROM bank 1\r\n\r\n`
      + '    [Y] get it by YMODEM   [X] by XMODEM   [Q] back to the menu: ');
    const send = ymodem => () => {
      this.say(`\r\n    It waits for you. Press Ctrl-], then F, then R.\r\n    Then ${ymodem ? 'only Enter, for YMODEM says what it is called.' : 'its name, ELEVEN.BAS, for XMODEM does not say it.'}\r\n    Ctrl-X ends it.\r\n`);
      new Sender(this, 'ELEVEN.BAS', pcBytes(ELEVEN), ymodem, good => {
        this.say(good ? '\r\n    You have it. It is on your card, in the folder BAS. In BASIC: LOAD "ELEVEN"\r\n' : '\r\n    It was ended.\r\n');
        this.more(() => this.menu());
      });
    };
    this.choose({ Y: send(true), X: send(false), Q: () => this.menu() });
  }
  colors() {
    let s = this.title('COLORS AND LETTERS');
    for (let bg = 0; bg < 8; bg++) {
      s += '    ';
      for (let fg = 0; fg < 16; fg++) s += look(fg >> 3, 30 + (fg & 7), 40 + bg) + ' ■ ';
      s += look(0) + '\r\n';
    }
    s += '\r\n';
    for (let r = 0; r < 8; r++) s += '    ' + Array.from({ length: 32 }, (_, i) => { const n = r * 32 + i; return [0, 7, 8, 9, 10, 11, 12, 13, 24, 26, 27, 127, 255].includes(n) ? ' ' : PC_LETTERS[n]; }).join(' ') + '\r\n';
    this.say(s + `\r\n    ${look(1)}bold${look(0)}  ${look(4)}underlined${look(0)}  ${look(5)}blinking${look(0)}  ${look(7)}reverse${look(0)}`);
    this.more(() => this.menu());
  }
  // Eleven chips. Who takes the last one wins. Whoever leaves four, or eight, has won
  eleven() {
    this.left = 11;
    this.say(this.title('ELEVEN') + '    There are eleven chips. Each of us takes one, two or three of them in turn,\r\n    and who takes the last one wins. You begin.\r\n');
    this.turn();
  }
  turn() {
    this.say(`\r\n    ${look(1, 33)}${'[■] '.repeat(this.left)}${look(0)}\r\n\r\n    How many do you take, ${this.left > 2 ? '1, 2 or 3' : this.left > 1 ? '1 or 2' : '1'}? `);
    const take = n => () => {
      this.left -= n;
      if (!this.left) { this.say(`\r\n    ${look(1, 32)}That was the last one. You win!${look(0)}\r\n`); this.more(() => this.menu()); return; }
      const mine = this.left % 4 || 1 + Math.floor(Math.random() * Math.min(3, this.left));
      this.left -= mine;
      this.say(`    I take ${mine}.\r\n`);
      if (!this.left) { this.say(`\r\n    ${look(1, 31)}And that was the last one. I win.${look(0)}\r\n`); this.more(() => this.menu()); } else this.turn();
    };
    this.choose(Object.fromEntries([1, 2, 3].filter(n => n <= this.left).map(n => [n, take(n)])));
  }
}
const ELEVEN = ['10 REM ELEVEN.BAS, FROM THE ELEVEN CHIPS BBS', '20 PRINT "ELEVEN CHIPS. TAKE 1, 2 OR 3 OF THEM."', '30 PRINT "WHO TAKES THE LAST ONE WINS."', '40 N=11', '50 PRINT N;"LEFT."',
  '60 INPUT "HOW MANY";T', '70 IF T<1 OR T>3 OR T>N OR T<>INT(T) THEN 60', '80 N=N-T', '90 IF N=0 THEN PRINT "YOU WIN!":END', '100 REM WHOEVER LEAVES FOUR, OR EIGHT, HAS WON',
  '110 M=N-4*INT(N/4):IF M=0 THEN M=1', '120 PRINT "I TAKE";M', '130 N=N-M', '140 IF N=0 THEN PRINT "I WIN.":END', '150 GOTO 50'].map(l => l + '\r\n').join('');
const WEB = { 'bbs.page/eleven.txt': ['This came from the web. That is: from the page that you have open, for a', 'browser does not let a page fetch just anything.', '',
  'With a real modem it is the same: it looks for the site, sends the file, and', 'VMH11 writes it to the card.'].map(l => l + '\r\n').join('') };
const MESSAGES = [
  ['Where am I?', 'You are in no computer but your own. This BBS is a part of the web page,', 'and it plays the other end of a telephone line. VMH11 does not know that:',
    'it has dialed a modem, and now it reads what comes, letter by letter.', '', 'What you see here is the work of a processor made of eight small logic',
    'chips. It reads the codes that move the cursor and choose the colors,', 'keeps its own copy of the screen, and has 640 steps of its clock for each', 'letter that comes.'],
  ['The real ones', 'The phone book has more than a hundred. People still run them at home, and', 'you can still write to others there, and play.', '',
    'A web page can\'t call them. A VMH11 with the card for it can, and so can', 'this page if you start it from your own PC. The manual says how:', 'docs/terminal.md'],
  ['Which key is whose', 'All the keys you press go to the one you have called. This BBS hears Esc', 'and the arrows too, though it has no use for them.', '',
    'Only Ctrl-] stays with VMH11. It opens the menus, and one of them hangs', 'up. Try it here: this page comes back as it was, for VMH11 remembers it.'],
];

// ---------------------------------------------------------------- the Linux machine
class Linux extends Peer {
  constructor(side) {
    super(side);
    this.bytes = utfBytes; this.app = null; this.esc = ''; this.now = 0;
    this.files = {
      'readme.txt': ['This is no real Linux. It is a few hundred lines in the web page, and they', 'pretend. But they say what a real one would say to a terminal:', '',
        '  ls, cat FILE     as you would think', '  less FILE        Space and b turn the page, j and k go by one line, q ends it',
        '  vi FILE          it scrolls a part of the screen: see how the last row stays', '  top              something that changes by itself. q ends it', '  exit             hangs up', '',
        'In vi: the arrows or h j k l, Ctrl-F and Ctrl-B, i to write and Esc to', 'stop, x, dd, o, :w, :q, :q! and :wq. Many others are missing.', '', 'Größe, naïve, “quotes”, and a box:', '┌──────┐', '│ UTF-8│', '└──────┘'],
      'numbers.txt': Array.from({ length: 200 }, (_, i) => `${i + 1} times ${i + 1} is ${(i + 1) ** 2}`),
    };
  }
  begin() { this.login(); }
  login() {
    this.question('\r\nThis is only in this web page. Any name will do, and any password.\r\n\r\nlinux login: ', name => {
      if (!name) { this.login(); return; }
      this.user = name.replace(/\W/g, '') || 'you';
      this.question('Password: ', () => { this.say('\r\nType help if you want to know what there is.\r\n'); this.prompt(); }, true);
    });
  }
  prompt() { this.question(`\x1b[1;32m${this.user}@linux\x1b[0m:\x1b[1;34m~\x1b[0m$ `, text => this.run(text.trim())); }
  broken(b) {
    if (b === 4 && !this.line && this.user) { this.say('logout\r\n'); this.leave(''); }
    else if (b === 3) { this.say('^C\r\n'); if (this.user) this.prompt(); else this.login(); }
  }
  run(text) {
    const [what, name] = text.split(/\s+/), file = this.files[name], no = why => { this.say(`${what}: ${why}\r\n`); this.prompt(); };
    if (!what) this.prompt();
    else if (what === 'help') { this.say(this.files['readme.txt'].map(l => l + '\r\n').join('')); this.prompt(); }
    else if (what === 'ls') { this.say(Object.keys(this.files).sort().join('  ') + '\r\n'); this.prompt(); }
    else if (what === 'date') { this.say(new Date().toString().slice(0, 24) + '\r\n'); this.prompt(); }
    else if (what === 'uname') { this.say('Nothing of the kind\r\n'); this.prompt(); }
    else if (what === 'clear') { this.say('\x1b[H\x1b[J'); this.prompt(); }
    else if (what === 'exit' || what === 'logout') this.leave('logout\r\n');
    else if (what === 'top') { this.app = new Top(this); this.app.draw(); }
    else if (!['cat', 'less', 'vi', 'vim'].includes(what)) no('command not found');
    else if (!name) no('which file?');
    else if (!file && what[0] !== 'v') no(`${name}: No such file or directory`);
    else if (what === 'cat') { this.say(file.map(l => l + '\r\n').join('')); this.prompt(); }
    else { this.app = new Vi(this, name, what === 'less'); this.app.draw(); }
  }
  done(text) { this.app = null; this.say(text); this.prompt(); }
  tick(steps) {
    this.now = steps;
    if (this.esc === '\x1b' && steps - this.escAt > CLOCK / 20) { this.esc = ''; if (this.app) this.app.key('\x1b'); }      // nothing came behind it: it was the key Esc
    if (this.app && this.app.tick) this.app.tick(steps);
  }
  pressed(b) {                          // an arrow is ESC [ A or ESC O A, and comes as one key
    if (this.esc || b === 27) {
      this.esc += String.fromCharCode(b);
      if (this.esc.length === 1) { this.escAt = this.now; return; }
      if (this.esc.length === 2 && !'[O'.includes(this.esc[1])) { this.esc = ''; if (this.app) { this.app.key('\x1b'); this.app && this.app.key(String.fromCharCode(b)); } return; }
      if (this.esc.length === 2 || b < 64) return;
      const k = this.esc; this.esc = '';
      const named = { A: 'up', B: 'down', C: 'right', D: 'left' }[k.slice(-1)] || { '5~': 'pgup', '6~': 'pgdn', '3~': 'x', '1~': '0', '4~': '$' }[k.slice(2)];
      if (named && this.app) this.app.key(named);
      return;
    }
    if (this.app) this.app.key(String.fromCharCode(b));
  }
}
// vi, and less, which is the same here but writes nothing. Rows 1 to 23 are the text, and only they scroll. Row 24 is its own
class Vi {
  constructor(shell, name, less) {
    Object.assign(this, { shell, name, less, top: 0, r: 0, c: 0, typing: false, colon: null, before: '', changed: false, said: '' });
    this.text = (shell.files[name] || ['']).slice();
    this.said = shell.files[name] ? `"${name}" ${this.text.length} lines` : `"${name}" [New]`;
  }
  say(s) { this.shell.say(s); }
  row(n) { return n < this.text.length ? this.text[n].slice(0, 80) : '\x1b[34m~\x1b[0m'; }
  draw() { this.say('\x1b[1;24r\x1b[H\x1b[J' + Array.from({ length: 23 }, (_, i) => at(i + 1, 1) + this.row(this.top + i)).join('')); this.status(); }
  status() {
    const left = this.colon !== null ? ':' + this.colon : this.typing ? '\x1b[1m-- INSERT --\x1b[0m' : this.said || (this.less ? '\x1b[7m' + this.name + '\x1b[0m' : '');
    this.say(at(24, 1) + '\x1b[K' + left + (this.colon !== null ? '' : this.less ? '' : at(24, 63) + `${this.r + 1},${this.c + 1}`) + (this.colon !== null ? '' : this.less ? at(24, 1) : at(this.r - this.top + 1, Math.min(this.c, 79) + 1)));
  }
  scroll(to) {                          // one or two lines scroll: the terminal moves its rows 1 to 23. More are written anew
    to = Math.max(0, Math.min(to, this.text.length - (this.less ? 23 : 1)));
    const n = to - this.top; if (!n) return;
    this.top = to;
    if (Math.abs(n) > 11) { this.draw(); return; }
    this.say('\x1b[1;23r');
    if (n > 0) for (let i = 0; i < n; i++) this.say(at(23, 1) + '\n' + this.row(to + 23 - n + i));
    else for (let i = -n - 1; i >= 0; i--) this.say(at(1, 1) + '\x1bM' + this.row(to + i));
    this.say('\x1b[1;24r');
  }
  go(r, c) {
    this.r = Math.max(0, Math.min(r, this.text.length - 1));
    this.c = Math.max(0, Math.min(c, this.text[this.r].length - (this.typing ? 0 : 1)));
    if (this.r < this.top) this.scroll(this.r); else if (this.r > this.top + 22) this.scroll(this.r - 22);
  }
  line() { this.say(at(this.r - this.top + 1, 1) + this.row(this.r) + (this.text[this.r].length < 80 ? '\x1b[K' : '')); this.changed = true; }       // (behind column 80 a VT100's cursor still stands on the last letter, and ESC [ K would take that)
  key(k) {
    this.said = '';
    if (this.less) { this.page(k); return; }
    if (this.colon !== null) this.command(k); else if (this.typing) this.type(k); else this.order(k);
    if (this.shell.app === this) this.status();
  }
  page(k) {
    if (k === 'q') { this.shell.done(at(24, 1) + '\x1b[K'); return; }
    const by = { ' ': 23, pgdn: 23, '\x06': 23, b: -23, pgup: -23, '\x02': -23, j: 1, down: 1, '\r': 1, k: -1, up: -1, g: -1e9, G: 1e9 }[k];
    if (by) this.scroll(this.top + by);
    this.status();
  }
  order(k) {
    const r = this.r - this.top + 1, two = this.before + k; this.before = '';
    const write = () => { this.typing = true; };
    switch (k) {
      case 'h': case 'left': case '\b': this.go(this.r, this.c - 1); break;
      case 'l': case 'right': case ' ': this.go(this.r, this.c + 1); break;
      case 'j': case 'down': this.go(this.r + 1, this.c); break;
      case 'k': case 'up': this.go(this.r - 1, this.c); break;
      case '\r': this.go(this.r + 1, 0); break;
      case '0': this.go(this.r, 0); break;
      case '$': this.go(this.r, 1e9); break;
      case 'G': this.go(1e9, 0); break;
      case '\x06': case 'pgdn': this.scroll(this.top + 21); this.go(Math.max(this.r, this.top), 0); break;
      case '\x02': case 'pgup': this.scroll(this.top - 21); this.go(Math.min(this.r, this.top + 22), 0); break;
      case 'i': write(); break;
      case 'a': write(); this.go(this.r, this.c + 1); break;
      case 'A': write(); this.go(this.r, 1e9); break;
      case 'o': this.text.splice(this.r + 1, 0, ''); write(); this.changed = true;
        if (r < 23) this.say('\x1b[1;23r' + at(r + 1, 1) + '\x1b[L\x1b[1;24r'); this.go(this.r + 1, 0); break;
      case 'x': { const t = this.text[this.r]; if (t) { this.text[this.r] = t.slice(0, this.c) + t.slice(this.c + 1); this.line(); this.go(this.r, this.c); } break; }
      case 'd': case 'g':
        if (two === 'gg') this.go(0, 0);
        else if (two === 'dd') {
          this.text.splice(this.r, 1); if (!this.text.length) this.text = [''];
          this.say('\x1b[1;23r' + at(r, 1) + '\x1b[M' + at(23, 1) + this.row(this.top + 22) + '\x1b[1;24r'); this.changed = true; this.go(this.r, 0);
        } else this.before = k;
        break;
      case ':': this.colon = ''; break;
    }
  }
  type(k) {
    const t = this.text[this.r], r = this.r - this.top + 1;
    if (k === '\x1b') { this.typing = false; this.go(this.r, this.c - 1); return; }
    if (['up', 'down', 'left', 'right'].includes(k)) { this.go(this.r + (k === 'down') - (k === 'up'), this.c + (k === 'right') - (k === 'left')); return; }
    if (k === '\r') {
      this.text.splice(this.r, 1, t.slice(0, this.c), t.slice(this.c)); this.line();
      if (r < 23) this.say('\x1b[1;23r' + at(r + 1, 1) + '\x1b[L\x1b[1;24r');
      this.go(this.r + 1, 0); this.line();
    } else if (k === '\b' || k === '\x7f') {
      if (this.c) { this.text[this.r] = t.slice(0, this.c - 1) + t.slice(this.c); this.c--; this.line(); }
    } else if (k >= ' ' && k.length === 1) { this.text[this.r] = t.slice(0, this.c) + k + t.slice(this.c); this.c++; this.line(); }
  }
  command(k) {
    if (k === '\x1b') this.colon = null;
    else if (k === '\b' || k === '\x7f') this.colon = this.colon ? this.colon.slice(0, -1) : null;
    else if (k !== '\r') { if (k >= ' ' && k.length === 1) this.colon += k; }
    else {
      const what = this.colon; this.colon = null;
      if (/^(w|wq|x)$/.test(what)) { this.shell.files[this.name] = this.text.slice(); this.changed = false; this.said = `"${this.name}" ${this.text.length} lines written`; }
      if (/^(q!|wq|x)$/.test(what) || what === 'q' && !this.changed) this.shell.done(at(24, 1) + '\x1b[K');
      else if (what === 'q') this.said = 'No write since last change (add ! to override)';
      else if (/^\d+$/.test(what)) this.go(what - 1, 0);
      else if (what && what !== 'w') this.said = `Not an editor command: ${what}`;
    }
  }
}
class Top {
  constructor(shell) { this.shell = shell; this.next = 0; this.round = 0; }
  draw() {
    const names = ['the page', 'the modem', 'the shell', 'top', 'eleven chips'], load = names.map((_, i) => Math.floor(Math.random() * (i ? 9 : 60)));
    let s = (this.round ? '\x1b[H' : '\x1b[H\x1b[J') + `top - ${new Date().toTimeString().slice(0, 8)}, and nothing of this is real\x1b[K\r\nTasks: \x1b[1m${names.length}\x1b[0m total, \x1b[1m1\x1b[0m running\x1b[K\r\n\x1b[K\r\n`
      + `\x1b[7m${'  PID  %CPU  COMMAND'.padEnd(79)}\x1b[0m\r\n`;
    names.map((n, i) => [load[i], n, 100 + 7 * i]).sort((a, b) => b[0] - a[0]).forEach(([l, n, id]) => { s += `${l > 20 ? '\x1b[1m' : ''}${String(id).padStart(5)} ${String(l).padStart(5)}  ${n}\x1b[0m\x1b[K\r\n`; });
    this.round++; this.next = this.shell.now + 2 * CLOCK; this.shell.say(s);
  }
  tick(steps) { if (steps >= this.next) this.draw(); }
  key(k) { if (k === 'q' || k === '\x03') this.shell.done('\r\n'); }
}

if (typeof module !== 'undefined') module.exports = { Modem, Board, Linux, Peer, PC_LETTERS, pcBytes };
