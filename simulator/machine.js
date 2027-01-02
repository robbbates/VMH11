'use strict';
/* VMH11, for the simulator page. tools/build_simulator.py puts this file
   into simulator/index.html, and tools/test_simulator.py runs it against tools/model.c.

   It does one instruction at a time and counts the clock steps that the instruction takes,
   so it is always at the same place after the same number of steps as the real machine. The UART
   is timed by those steps too. docs/cheat-sheet.md has the instructions, and gal/steps.txt what
   happens in each step. */

const CLOCK = 7372800;                  // steps a second
const FIFO = 16;
const BANK = 16384, BANKS = 32;          // a ROM bank, and how many the flash has

// A card on the expansion header with a second UART, at $FEF0 to $FEF7, and on its other side a modem: simulator/modem.js. Only the terminal, ROM bank 29, has one here.
// It is the same chip as the first one, and goes by the same clock. What is left out is what that ROM does not use: the loop and the interrupts
class Second {
  constructor() { this.there = false; this.modem = null; this.power(); }
  power() {
    this.scr = Math.random() * 256 & 255;
    this.queue = []; this.at = 0;       // what the modem has still to say, and how far into that it is
    this.call = false;                  // /DCD: there is a call
    this.reset();
    if (this.modem) this.modem.power();
  }
  reset() {                             // (the modem keeps its call: RESET is not for it)
    this.divisor = 1; this.lcr = this.mcr = 0;
    this.came = []; this.room = 1; this.trigger = 1; this.stop = false; this.lost = 0;
    this.nextIn = this.lineFree = 0; this.waiting = 0;
  }
  charSteps() { return 160 * this.divisor; }
  says(bytes) {                         // the modem says something
    if (this.at === this.queue.length) { this.queue = []; this.at = 0; this.nextIn = Math.max(this.nextIn, this.steps + this.charSteps()); }
    for (const b of bytes) this.queue.push(b);
  }
  unsaid() { return this.queue.length - this.at; }
  catchUp(steps) {
    this.steps = steps;
    while (this.at < this.queue.length && steps >= this.nextIn) {
      if (this.stop || !(this.mcr & 2)) { this.nextIn = steps + this.charSteps(); break; }       // /RTS says wait
      if (this.came.length < this.room) this.came.push(this.queue[this.at]); else this.lost++;
      this.at++;
      if ((this.mcr & 0x20) && this.came.length >= this.trigger) this.stop = true;
      this.nextIn += this.charSteps();
    }
    while (this.waiting && steps >= this.lineFree) { this.waiting--; this.lineFree += this.charSteps(); }
  }
  read(reg, steps) {
    if (reg === 7) return this.scr;
    if (reg === 3) return this.lcr;
    if (reg === 4) return this.mcr;
    if (reg === 6) return 0x10 | (this.call ? 0x80 : 0);
    if (this.lcr & 0x80 && reg < 2) return reg ? this.divisor >> 8 : this.divisor & 255;
    this.catchUp(steps);
    if (reg === 5) return (this.waiting ? 0 : steps < this.lineFree ? 0x20 : 0x60) | (this.came.length ? 1 : 0);
    if (reg === 0 && this.came.length) {
      const c = this.came.shift();
      if (!this.came.length) this.stop = false;
      return c;
    }
    return 0;
  }
  write(reg, v, steps) {
    this.catchUp(steps);
    if (reg === 7) this.scr = v;
    else if (reg === 3) this.lcr = v;
    else if (reg === 4) this.mcr = v;
    else if (reg < 2 && this.lcr & 0x80) this.divisor = (reg ? this.divisor & 255 | v << 8 : this.divisor & 0xFF00 | v) || 1;
    else if (reg === 2) {
      this.room = v & 1 ? FIFO : 1; this.trigger = [1, 4, 8, 14][v >> 6];
      if (v & 2) { this.came = []; this.stop = false; }
      if (v & 4) this.waiting = 0;
    } else if (reg === 0) {
      if (steps >= this.lineFree && !this.waiting) this.lineFree = steps + this.charSteps(); else this.waiting++;
      if (this.modem) this.modem.hear(v, steps);
    }
  }
}

class Machine {
  constructor() {
    this.rom = new Uint8Array(BANK * BANKS);
    this.rom.fill(0xFF);                // as a new flash chip is
    this.bank = 0;                      // what the five toggles say
    this.ram = new Uint8Array(65536);
    this.steps = 0;
    this.pc = this.mar = this.a = this.cy = 0;
    this.toSend = [];                   // what the terminal has still to send
    this.sentAt = 0;                    // how far into toSend it is
    this.out = [];                      // what the machine has sent, for the terminal to take
    this.feed = [];                     // keys to type one at a time, each when the machine waits for one
    this.card = new Card();             // the SD card on J3
    this.panel = new Panel();           // the keys and digits on J4. It is there only if this.panel.there says so
    this.second = new Second();         // the card with a second UART, there too. It is there only if this.second.there says so
    this.reset();
  }

  powerUp() {                           // RAM comes up holding anything at all
    this.scr = Math.random() * 256 & 255;
    for (let i = 0; i < 65536; i++) this.ram[i] = Math.random() * 256;
    this.card.power();                  // the card loses its power too, and so does the panel
    this.panel.power();
    this.second.power();
    this.reset();
  }

  reset() {                             // PC and the UART start again. MAR, A and RAM stay as they are
    this.pc = 0;
    this.lostAt = -1;                   // where it met a code that no instruction has
    this.divisor = 1;                   // the UART: the speed,
    this.setSpeed = false;              //   bit 7 of the line control register,
    this.lcr = 0;                       //   that register, which reads back what was stored,
    this.came = [];                     //   characters in and not read yet,
    this.room = 1;                      //   how many it has room for (16 once the FIFOs are on),
    this.trigger = 1;                   //   at how many RTS says stop,
    this.flow = false;                  //   whether RTS works by itself,
    this.stop = false;                  //   what RTS says now,
    this.lost = 0;                      //   and characters that came when it had no room
    this.nextIn = 0;                    // when the next character will all have come
    this.waiting = [];                  // characters behind the one that is going out, as [it, when it was stored]
    this.lineFree = 0;                  // when the one going out has gone
    this.ier = this.mcr = 0;            // two registers that read back what was stored
    this.over = false;                  // bit 1 of the line status: one was lost
    this.loop = false;                  // it hears itself, and nobody else,
    this.round = [];                    //   and these are on their way, as [when, it]
    this.asks = 0;                      // looks at the keyboard in a row, each soon after the one before
    this.askedAt = 0;
    this.card.pins(0, this.steps);      // the UART's spare pins all go high,
    this.panel.reset();                 //   and so do the panel's three wires
    this.second.reset();
  }                                     // (this.scr, its spare register, keeps what it had)

  // A start bit, 8 bits and a stop bit, each of 16 x the divisor steps
  charSteps() { return 160 * this.divisor; }

  // ---- the terminal's end of the line ----
  send(bytes) {
    if (this.sentAt === this.toSend.length) {   // the line was quiet: the first one starts now
      this.toSend = []; this.sentAt = 0;
      this.nextIn = Math.max(this.nextIn, this.steps + this.charSteps());
    }
    for (const b of bytes) this.toSend.push(b);
  }
  unsent() { return this.toSend.length - this.sentAt + this.feed.length; }
  stopSending() { this.toSend = []; this.sentAt = 0; this.feed = []; }
  // Keys for a program that may be busy. B8Script under CP/M looks at the keyboard now and then
  // while it runs a program, to see whether Ctrl-C was pressed: it holds one key that it finds
  // so, and loses a second. So each of these keys is sent only when the machine has looked three
  // times running, each within 16,000 steps of the one before, with nothing sent between: then
  // it is waiting. (While it works, B8Script's looks are 50,000 steps apart and more.)
  type(bytes) { for (const b of bytes) this.feed.push(b); }
  waits() { return this.asks >= 3; }
  // A key of the panel goes down, or up if n is -1. One may still be down: it goes up first
  finger(n) { this.panel.fingers.push(n); }

  // ---- the UART ----
  catchUp() {                           // do what the line did since the last time
    while (this.round.length && this.steps >= this.round[0][0]) this.take(this.round.shift()[1]);
    while (this.sentAt < this.toSend.length && this.steps >= this.nextIn) {
      if (this.stop || !(this.mcr & 2) || this.loop) { this.nextIn = this.steps + this.charSteps(); break; }    // RTS says wait
      const c = this.toSend[this.sentAt++];
      if (!this.loop) this.take(c);
      this.nextIn += this.charSteps();
    }
    while (this.waiting.length && this.steps >= this.lineFree) {
      const [c, from] = this.waiting.shift();
      this.lineFree = Math.max(this.lineFree, from) + this.charSteps();
      if (this.loop) this.round.push([this.lineFree, c]);
      else this.say(c);
    }
  }
  say(c) { this.out.push(c); }          // a character has gone
  take(c) {                             // a character has come
    if (this.came.length < this.room) this.came.push(c);
    else { this.lost++; this.over = true; if (this.room === 1) this.came[0] = c; }
    if (this.flow && this.came.length >= this.trigger) this.stop = true;
  }
  uartRead(reg) {
    if (reg === 6) {                    // bit 7: the card's data line, upside down. Bit 4: /CTS, which R7 holds low
      const m = this.mcr;
      return this.loop ? (m & 1) << 5 | (m & 2) << 3 | (m & 12) << 4 : this.card.msr() | 0x10;
    }
    if (reg === 3) return this.lcr;
    if (reg === 7) return this.scr;
    if (reg === 4) return this.mcr;
    if (reg === 2) return this.room === 1 ? 1 : 0xC1;
    if (reg === 1) return this.setSpeed ? this.divisor >> 8 : this.ier;
    if (reg === 0 && this.setSpeed) return this.divisor & 0xFF;
    this.catchUp();
    if (reg === 5) {
      if (this.steps - this.askedAt > 16000) this.asks = 0;
      this.asks++; this.askedAt = this.steps;
      if (this.feed.length && this.asks >= 3 && !this.came.length && this.sentAt === this.toSend.length) this.send([this.feed.shift()]);
      const over = this.over ? 2 : 0;
      this.over = false;
      return (this.waiting.length ? 0 : this.steps < this.lineFree ? 0x20 : 0x60) | (this.came.length ? 1 : 0) | over;
    }
    if (reg === 0 && !this.setSpeed && this.came.length) {
      const c = this.came.shift();
      if (!this.came.length) this.stop = false;
      this.asks = 0;
      return c;
    }
    return 0;
  }
  uartWrite(reg, v) {
    if (reg === 0 && this.setSpeed) this.divisor = this.divisor & 0xFF00 | v || 1;
    else if (reg === 1 && this.setSpeed) this.divisor = this.divisor & 0xFF | v << 8 || 1;
    else if (reg === 0) {
      this.catchUp();                   // (without the FIFOs, a character that still waits is stored over)
      if (this.waiting.length === this.room) this.waiting.pop();
      this.waiting.push([v, this.steps]); this.asks = 0;
      this.catchUp();
    } else if (reg === 1) this.ier = v & 15;
    else if (reg === 7) this.scr = v;
    else if (reg === 2) {
      this.catchUp();
      this.room = v & 1 ? FIFO : 1;
      if (v & 2) { this.came = []; this.stop = false; }
      if (v & 4) this.waiting = [];
      this.trigger = [1, 4, 8, 14][v >> 6];
    } else if (reg === 3) { this.lcr = v; this.setSpeed = v > 127; }
    else if (reg === 4) {
      this.catchUp();
      this.mcr = v & 0x3F; this.flow = (v & 0x22) === 0x22; this.loop = (v & 16) > 0;
      this.card.pins(this.loop ? 0 : v, this.steps);     // (in the loop its pins stay high)
    }
  }

  // ---- the processor: run until this many steps have gone by ----
  run(until) {
    const rom = this.rom.subarray(this.bank * BANK, (this.bank + 1) * BANK), ram = this.ram;
    let { pc, mar, a, cy, steps } = this;

    const next = () => { const b = rom[pc]; pc = pc + 1 & BANK - 1; return b; };        // the next byte of ROM
    const io = () => mar >= 0xFEF0 && mar <= 0xFEFF;            // the UART, and the expansion header with the panel on it, or nothing
    const panel = () => this.panel.there && mar === 0xFEF0;
    const load = () => {                // the byte at MAR
      if (!io()) return ram[mar];
      this.steps = steps;               // (the UART goes by the clock)
      return mar & 8 ? this.uartRead(mar & 7) : this.second.there ? this.second.read(mar & 7, steps) : panel() ? this.panel.read(steps) : 0xFF;
    };
    const store = v => {
      if (!io()) ram[mar] = v;
      else if (mar & 8) { this.steps = steps; this.uartWrite(mar & 7, v); }
      else if (this.second.there) this.second.write(mar & 7, v, steps);
      else if (panel()) this.panel.wires(v, steps);
    };
    const on = () => { mar = mar + 1 & 0xFFFF; };
    const cell = () => { mar = 0xFE00 | next(); };
    const alu = (f, b) => {             // A and the carry, from A and another byte
      let t;
      switch (f) {
        case 0: a = b; break;
        case 1: a &= b; break;
        case 2: a |= b; break;
        case 3: a ^= b; break;
        case 4: t = a + b; a = t & 255; cy = t >> 8; break;
        case 5: t = a + b + cy; a = t & 255; cy = t >> 8; break;
        case 6: t = a - b; a = t & 255; cy = t < 0 ? 1 : 0; break;
        case 7: t = a - b - cy; a = t & 255; cy = t < 0 ? 1 : 0; break;
      }
    };
    const back = f => {                 // opS, INC and DEC on the byte at MAR: two steps
      steps++;
      const b = load();
      if (f === 0) a = b + 1 & 255; else if (f === 1) a = b - 1 & 255; else alu(f, b);
      steps++;
      store(a);
      if (f === 1) mar = mar & 0xFF00 | a; else on();           // DEC leaves MAR where the byte points
    };
    const pop = () => { back(1); steps++; a = load(); };
    const storeAt = () => { steps++; mar = mar & 0xFF00 | load(); steps++; store(a); };  // STA (cell)
    const taken = f => {                // will this jump be taken?
      switch (f) {
        case 1: return cy === 1 || a === 0;
        case 2: return a === 0;
        case 3: return a !== 0;
        case 4: return cy === 1;
        case 5: return cy === 0;
        case 6: return a > 127;
        case 7: return a < 128;
      }
      return true;
    };
    const page = () => { steps++; mar = mar & 0xFF | next() << 8; };                    // a page from the ROM to MAR high
    const lmp = () => { steps++; mar = load() << 8 | a; steps++; };                      // LMP: the byte at MAR is the page, and A the low half
    const disp = f => {                 // DISP: the byte at MAR is both halves of a jump. (On the board an LMPD stays if /IRQ or the UART asks: here nobody does)
      const jump = taken(f);
      steps++; const place = load();
      if (jump) pc = (place & 31) << 8 | place;
      on();
    };
    const walk = () => {                // NXA and NXD: add 1 to the pointer whose low half MAR is on, and point MAR there. Says if it went over the end of a page
      steps++; a = load() + 1 & 255;
      steps++; store(a); on();
      if (a) return false;
      steps++; a = load() + 1 & 255;
      steps++; store(a); mar = a << 8;
      return true;
    };
    const loadOn = () => { steps++; a = load(); on(); };        // LDA M+, the last step of LMPA and of NXA

    while (steps < until) {
      const code = next(), f = code & 7;
      steps++;
      if (code >= 0x80) mar = 0xFE00 | code & 15;       // an instruction on a register: its number is in the code

      switch (code >> 3) {              // eight codes, or sixteen
        case 0x00: steps++;                                                           // op A
          if (f === 0) { const t = a >> 1 | cy << 7; cy = a & 1; a = t; } else alu(f, a);
          break;
        case 0x01: steps++; alu(f, next()); break;                                    // op #n
        case 0x02: {                                                                  // the short form: it stays in the page of its second byte
          steps++;
          const page = pc & 0x3F00, low = next();
          if (taken(f)) pc = page | low;
          break;
        }
        case 0x04: steps++; cell(); back(f); break;                                   // INC, DEC and opS of a cell
        case 0x05: disp(f); break;                                                    // DISP
        case 0x06: {                                                                  // a jump, the long form
          steps += 2;
          const page = next(), low = next();
          if (taken(f)) pc = (page & 63) << 8 | low;
          break;
        }
        case 0x07: back(f); break;                                                    // the same, of M+
        case 0x0C: steps++; alu(f, load()); on(); break;                              // op M+
        case 0x0D: steps++; cell(); steps++; alu(f, load()); break;                   // op cell
        case 0x0E: mar = 0xFE08 | f; if (walk()) loadOn(); else { lmp(); loadOn(); } break; // NXA i
        case 0x0F: mar = 0xFE08 | f; if (walk()) loadOn(); else { lmp(); disp(0); } break; // NXD i: over the end of a page it is NXA
        case 0x10: case 0x11: steps++; a = load(); on(); break;                       // LDA r
        case 0x12: case 0x13: steps++; store(a); on(); break;                         // STA r
        case 0x14: case 0x15: back(0); break;                                         // INC r
        case 0x16: case 0x17: back(4); break;                                         // ADDS r
        case 0x18: case 0x19: steps++; mar = load(); steps++; mar |= next() << 8; break; // LML r,#p
        case 0x1A: steps++; store(next()); on(); break;                               // STC v,#n
        case 0x1B: steps++; mar = mar & 0xFF00 | load(); break;                       // LML i
        case 0x1C: steps++; a ^= load(); on(); break;                                 // XOR v
        case 0x1D: pop(); break;                                                      // POP i
        case 0x1E: back(5); break;                                                    // ADCS v
        case 0x1F: storeAt(); break;                                                  // STA (i)
        default:                        // and one code each
          switch (code) {
            case 0x19: steps++; cell(); storeAt(); break;                             // STA (cell)
            case 0x1A: {                                                              // RET: jump to the address in a cell and the one after it
              steps++; cell();
              steps++; const page = load(); on();
              steps++; const low = load(); on();
              pc = (page & 63) << 8 | low;
              break;
            }
            case 0x1C: steps++; mar = next(); page(); break;                          // LML #n,#p
            case 0x1D: {                                                              // CALL: a cell, the way back for it, and where to go
              steps++; cell();
              steps++; store(next()); on();
              steps++; store(next()); on();
              steps += 2;
              const page = next(), low = next();
              pc = (page & 63) << 8 | low;
              break;
            }
            case 0x1E: steps++; cell(); steps++; mar = load(); page(); break;         // LML cell,#p
            case 0x41: steps++; store(a); on(); break;                                // STA M+
            case 0x42: {                                                              // a block: bytes of ROM to memory, up to and with one that is 0
              let b;
              do { steps++; b = next(); store(b); on(); } while (b);
              break;
            }
            case 0x44: steps++; store(next()); on(); break;                           // STI #n
            case 0x45: lmp(); disp(5); break;                                         // LMPD JNC: LMP, and straight on into DISP JNC
            case 0x46: steps++; mar = mar & 0xFF00 | load(); break;                   // LML M+
            case 0x47: lmp(); disp(3); break;                                         // LMPD JNZ
            case 0x49: steps++; mar = mar & 0xFF00 | next(); break;                   // LML #n
            case 0x4A: steps++; mar = mar & 0xFF | load() << 8; break;                // LMH M+
            case 0x4D: steps++; mar = mar & 0xFF | a << 8; break;                     // LMH A
            case 0x4E: steps++; mar = load(); page(); break;                          // LML M+,#p
            case 0x50: steps++; cell(); steps++; store(a); break;                     // STA cell
            case 0x52: steps++; mar = mar & 0xFF00 | a; break;                        // LML A
            case 0x53: steps++; cell(); pop(); break;                                 // POP cell
            case 0x54: steps++; cell(); steps++; store(next()); on(); break;          // STC cell,#n
            case 0x55: steps++; cell(); steps++; store(next()); on(); steps++; store(next()); on(); break; // STC cell,#a,#b
            case 0x56: lmp(); loadOn(); break;                                        // LMPA: LMP, and straight on into LDA M+
            case 0x57: steps++; cell(); steps++; mar = mar & 0xFF00 | load(); break;  // LML cell
            case 0x58: page(); break;                                                 // LMH #n
            case 0x59: steps++; cell(); break;                                        // LDM cell
            case 0x5A: steps++; load(); on(); break;                                  // INM
            case 0x5C: steps++; mar = a; page(); break;                               // LML A,#p
            case 0x5D: lmp(); break;                                                  // LMP
            case 0x5F: lmp(); disp(0); break;                                         // LMPD
            default:                    // No instruction has this code. What the board would do is not known: here it stops
              this.lostAt = pc - 1 & BANK - 1;
              pc = this.lostAt; steps = Math.max(steps, until);
          }
      }
    }

    Object.assign(this, { pc, mar, a, cy, steps });
    this.catchUp();
  }
}

/* The panel on J4: 24 keys and 8 digits, behind a TM1638 (docs/panel.md). It is tools/model.c's again, and as strict: what it
   finds wrong with how it is driven goes in .wrong. A store to $FEF0 sets its three wires, bit 0 the data, bit 1 the clock and
   bit 2 the select, and a read of $FEF0 gives the data wire in bit 7. A step is 135.6 ns, and the chip minds its times */
class Panel {
  constructor() {
    this.there = false;                 // is it plugged in?
    this.lit = new Uint8Array(16);      // what is lit: an even byte is a digit's segments, a to g and the point, and an odd one two lamps
    this.on = false;                    // the lights are on at all
    this.keys = 0;                      // bit n: key n is down
    this.fingers = [];                  // what the hand does next: the number of a key that goes down, or -1 for up
    this.moved = 0;                     // when it did the last thing
    this.wrong = [];
    this.power();
  }
  power() {                             // it wakes up with junk in it, and dark
    for (let i = 0; i < 16; i++) this.lit[i] = Math.random() * 256;
    this.on = false;
    this.fell = this.rose = this.letGo = this.asked = this.settled = -1e9;
    this.reset();
  }
  reset() {                             // the machine's reset lets go of the three wires. What is lit stays lit
    this.stb = this.clk = this.dio = 1;
    this.pulls = this.reading = this.lights = this.fixed = false;     // pulls: the chip holds the data wire low. The others are the last order
    this.nbits = this.byte = this.sent = 0;
    this.place = -1;                    // where the next byte goes, or -1 if it is an order
  }
  bad(what) { if (this.wrong.length < 20) this.wrong.push(what); }
  need(what, steps, least) {            // least is in ns
    const ns = steps * 1e9 / CLOCK;
    if (ns < least) this.bad(`${what} is ${Math.round(ns)} ns, and ${least} is the least`);
  }
  // A finger is on a key for a tenth of a second at least, and off for a twentieth: a click of the mouse can be quicker than
  // the ROM's look at the keys. With a second key the first is let go: a hand that types fast on a PC's keyboard overlaps them
  hand(steps) {
    while (this.fingers.length) {
      const next = this.fingers[0], since = steps - this.moved;
      if (this.keys) {
        if (since < CLOCK / 10) return;
        this.keys = 0; this.moved = steps;
        if (next < 0) this.fingers.shift();
      } else if (next < 0) this.fingers.shift();
      else {
        if (since < CLOCK / 20) return;
        this.keys = 1 << next; this.moved = steps; this.fingers.shift();
      }
    }
  }
  took(b, steps) {                      // a whole byte has come
    if (this.place >= 0) {
      if (!this.lights) this.bad('a byte for the lights, and the last order was to send the keys');
      this.lit[this.place] = b;
      this.place = this.fixed ? -1 : this.place + 1 & 15;
    } else if (b >> 6 === 1) {
      this.fixed = (b & 4) > 0; this.reading = (b & 2) > 0; this.lights = !this.reading; this.asked = steps; this.sent = 0;
    } else if (b >> 6 === 3) this.place = b & 15;
    else if (b >> 6 === 2) this.on = (b & 8) > 0;
    else this.bad('a byte that is no order');
  }
  wires(v, steps) {
    const stb = v >> 2 & 1, clk = v >> 1 & 1, dio = v & 1;
    if (clk !== this.clk && !this.stb && !stb) {
      if (clk) {
        this.need('the clock low', steps - this.fell, 400);
        if (dio !== this.dio) this.bad('the data changed as the clock rose');
      } else this.need('the clock high', steps - this.rose, 400);
    }
    if (stb !== this.stb) {
      if (stb) {
        this.need('from the last clock to the select going high', steps - this.rose, 1000);
        if (this.nbits) this.bad('the select went high in the middle of a byte');
        this.pulls = false;
      } else {
        this.need('the select high', steps - this.letGo, 1000);
        if (clk !== this.clk || !clk) this.bad('the clock is not high and still as the select goes low');
        this.nbits = this.byte = 0; this.reading = false; this.place = -1;
      }
    } else if (!stb && clk && !this.clk && !this.reading) {         // the clock rose: a bit for the chip, the lowest first
      this.byte |= dio << this.nbits;
      if (++this.nbits === 8) { const b = this.byte; this.nbits = this.byte = 0; this.took(b, steps); }
    } else if (!stb && !clk && this.clk && this.reading) {          // the clock fell: a bit from the chip. Bits 3 and 7 of a byte are no keys
      this.need('from the command to the first key', steps - this.asked, 2000);
      if (this.sent >= 32) this.bad('more than four bytes of keys were asked for');
      const bit = this.sent & 7;
      this.pulls = !((bit & 3) !== 3 && this.keys >> 6 * (this.sent >> 3) + bit - (bit > 2 ? 1 : 0) & 1);
      this.sent++; this.settled = steps;
    }
    if (clk !== this.clk) { if (clk) this.rose = steps; else this.fell = steps; }
    if (stb && !this.stb) this.letGo = steps;
    this.stb = stb; this.clk = clk; this.dio = dio;
  }
  read(steps) {                         // 300 ns for the chip to let go of the wire, and 100 for the resistor to pull it up
    if (this.reading && !this.stb) this.need('from the clock to the look at the data', steps - this.settled, 400);
    return this.dio && !this.pulls ? 0xFF : 0x7F;
  }
  digits() { return Array.from({ length: 8 }, (_, i) => this.there && this.on ? this.lit[2 * i] : 0); }
}

/* An SD card on J3, talked to in the simple way (SPI). It is tools/model.c's card again, and
   as strict: what it finds wrong with how it is driven goes in .wrong. Four of the UART's
   pins, each upside down:
       MCR bit 0, /DTR   data to the card       MCR bit 3, /OUT2   select
       MCR bit 2, /OUT1  clock                  MSR bit 7, /DCD    data from the card
   The card takes a bit as the clock rises, and changes its own as the clock falls. */
class Card {
  constructor() {
    this.sectors = new Map();           // the sectors that hold something: number -> 512 bytes
    this.size = 8388608;                // 4 GB
    this.in = true;                     // it is in the slot
    this.cs = this.clk = this.mosi = 1; // the pins, 1 = high
    this.ncr = 1; this.tok = 2; this.busy = 20; this.tries = 3;        // how slow it is to answer
    this.wrong = [];
    this.rose = 0;
    this.changed = false;               // a sector was written: the page keeps the card then
    this.power();
  }
  power() {                             // as a card is when it is put in
    this.swapped = false;
    this.state = 0;                     // 0 power, 1 idle, 2 ready
    this.woke = 0;                      // clocks with select and data high: 74 make it listen
    this.app = this.saw8 = false; this.left = this.tries;
    this.inByte = this.inBits = 0;
    this.outCur = 0xFF; this.outBit = 0; this.risen = false; this.filler = true;
    this.q = []; this.busyLeft = 0;
    this.cmd = []; this.writing = 0; this.gap = 0; this.wbuf = [];
  }
  // It was out of its slot, or in a PC, while the machine was on. Then a ROM may ask it something before it knows: nothing comes back, and the ROM starts it again
  swap() { this.power(); this.swapped = true; }
  put(inside) { this.in = inside; this.swap(); }
  bad(what) { if (this.wrong.length < 20) this.wrong.push(what); }
  answer(r1) { for (let i = 0; i < this.ncr; i++) this.q.push(0xFF); this.q.push(r1); }
  static crc7(bytes) {
    let c = 0;
    for (const b of bytes) for (let i = 7; i >= 0; i--) { c <<= 1; if ((b >> i ^ c >> 7) & 1) c ^= 9; c &= 127; }
    return c << 1 | 1;
  }
  static crc16(bytes) {
    let c = 0;
    for (const b of bytes) { c ^= b << 8; for (let i = 0; i < 8; i++) c = c & 0x8000 ? (c << 1 ^ 0x1021) & 0xFFFF : c << 1 & 0xFFFF; }
    return c;
  }
  command() {
    const c = this.cmd, n = c[0] & 63, arg = (c[1] << 24 | c[2] << 16 | c[3] << 8 | c[4]) >>> 0;
    const idle = this.state < 2 ? 1 : 0, app = this.app, sum = Card.crc7(c.slice(0, 5)) === c[5];
    this.app = false;
    if (!(c[5] & 1)) this.bad("a command's last bit was not 1");
    if (this.state === 0) {             // it only knows command 0, and only after its 74 clocks
      if (n !== 0) return this.swapped ? undefined : this.bad('a command before command 0');
      if (this.woke < 74) return this.bad('command 0 before 74 clocks with select and data high');
      if (!sum) return this.bad('command 0 with a wrong checksum');
    }
    if (n === 0) {
      if (!sum) { this.bad('command 0 with a wrong checksum'); return this.answer(9); }
      this.state = 1; this.saw8 = false; this.left = this.tries;
      this.answer(1);
    } else if (n === 8) {
      if (!sum) { this.bad('command 8 with a wrong checksum'); return this.answer(8 | idle); }
      if (arg >>> 12 || (arg >> 8 & 15) !== 1) this.bad('command 8 did not ask for 3.3 volts and nothing else');
      if (!idle) this.bad('command 8 on a card that has started');
      this.saw8 = true;
      this.answer(idle); this.q.push(0, 0, arg >> 8 & 15, arg & 255);
    } else if (n === 55) {
      this.app = true;
      this.answer(idle);
    } else if (n === 41 && app) {
      if (arg & 0xBFFFFFFF) this.bad('command 41 with bits set that should be 0');
      if (!this.saw8) this.bad('command 41 before command 8');
      if (this.state === 1 && arg >>> 30 & 1 && this.saw8 && this.left-- <= 0) this.state = 2;
      this.answer(this.state < 2 ? 1 : 0);
    } else if (n === 58) {
      this.answer(idle); this.q.push(this.state === 2 ? 0xC0 : 0, 0xFF, 0x80, 0);
    } else if ((n === 17 || n === 24) && this.state === 2) {
      if (arg >= this.size) return this.answer(0x40);
      this.answer(0);
      if (n === 17) {
        const d = this.sectors.get(arg) || new Uint8Array(512), sum16 = Card.crc16(d);
        for (let i = 0; i < this.tok; i++) this.q.push(0xFF);
        this.q.push(0xFE, ...d, sum16 >> 8, sum16 & 255);
      } else { this.writing = 1; this.gap = 0; this.wsec = arg; }
    } else {
      if (n === 17 || n === 24) this.bad('a sector was asked for before the card had started');
      this.answer(4 | idle);            // a command it does not know
    }
  }
  byte(b) {                             // a whole byte has come in
    const wasFiller = this.filler;      // the byte that went out meanwhile was only the line at rest
    if (this.writing === 2) {
      this.wbuf.push(b);
      if (this.wbuf.length === 514) {
        this.writing = 0;
        this.sectors.set(this.wsec, Uint8Array.from(this.wbuf.slice(0, 512)));
        this.changed = true;
        this.q.push(0xE5);              // "taken"
        this.busyLeft = this.busy;
      }
      return;
    }
    if (this.writing === 1) {
      if (!wasFiller) return;           // its own answer was still going out
      if (b === 0xFF) { this.gap++; return; }
      if (b !== 0xFE) { this.bad('something other than $FE where a sector to write should start'); this.writing = 0; return; }
      if (this.gap < 1) this.bad("no byte's gap between the answer and the $FE of a sector to write");
      this.writing = 2; this.wbuf = [];
      return;
    }
    if (!this.cmd.length) {
      if (b === 0xFF) return;
      if (!wasFiller) return this.bad('a command sent while the card was still answering, or busy');
      if ((b & 0xC0) !== 0x40) return this.bad('a byte that is no command and not $FF');
    }
    this.cmd.push(b);
    if (this.cmd.length === 6) { this.command(); this.cmd = []; }
  }
  nextOut() {
    this.outBit = 0;
    if (this.q.length) { this.outCur = this.q.shift(); this.filler = false; }
    else if (this.busyLeft > 0) { this.busyLeft--; this.outCur = 0; this.filler = false; }
    else { this.outCur = 0xFF; this.filler = true; }
  }
  pins(mcr, steps) {                    // the ROM stored this in the modem control register
    const cs = mcr & 8 ? 0 : 1, clk = mcr & 4 ? 0 : 1, mosi = mcr & 1 ? 0 : 1;
    const rise = clk && !this.clk, fall = !clk && this.clk;
    if (this.in) {
      if (rise && (mosi !== this.mosi || cs !== this.cs)) this.bad('data or select changed as the clock rose');
      if (!rise && !fall && clk && !cs && !this.cs && mosi !== this.mosi) this.bad('data changed while the clock was high');
      if (cs !== this.cs) {
        if (!this.cs && this.inBits) this.bad('the card was let go in the middle of a byte');
        if (cs && (this.q.length || this.writing)) this.bad('the card was let go before its answer had been fetched');
        if (cs) { this.q = []; this.writing = 0; this.cmd = []; }
        this.inBits = 0; this.risen = false;
        if (!cs) this.nextOut();
      }
      if (rise) {
        if (this.state < 2 && this.rose && steps - this.rose < 19) this.bad('a clock faster than 400 kHz before the card had started');
        this.rose = steps;
        if (cs) { if (mosi && this.woke < 1000) this.woke++; }
        else {
          this.inByte = (this.inByte << 1 | mosi) & 255;
          this.risen = true;
          if (++this.inBits === 8) { this.inBits = 0; this.byte(this.inByte); }
        }
      }
      if (fall && !cs && this.risen) {  // the next bit, or the next byte, goes on the line
        this.risen = false;
        if (++this.outBit === 8) this.nextOut();
      }
    }
    this.cs = cs; this.clk = clk; this.mosi = mosi;
  }
  msr() {                               // with no card, or a card let go, the line is pulled high
    const line = this.in && !this.cs ? this.outCur >> 7 - this.outBit & 1 : 1;
    return line ? 0 : 0x80;
  }

  // ---- the files on it, as docs/sd-card.md lays them out. tools/card.py does the same
  // A part of the card as an image: its sectors from first on, up to the last of so many that
  // holds something. The whole card would be 960 MB, nearly all zeros: pieces() gives that, a megabyte at a time
  image(first, count) {
    let last = first - 1;
    for (const [n, d] of this.sectors) if (n > last && n < first + count && d.some(b => b)) last = n;
    const out = new Uint8Array((last + 1 - first) * 512);
    for (const [n, d] of this.sectors) if (n >= first && n <= last) out.set(d, (n - first) * 512);
    return out;
  }
  *pieces() {
    const end = this.imageSize(0, ALL) / 512, by = new Map();
    for (const [n, d] of this.sectors) if (d.some(b => b)) { if (!by.has(n >> 11)) by.set(n >> 11, []); by.get(n >> 11).push([n & 2047, d]); }
    for (let i = 0; i * 2048 < end; i++) {
      const piece = new Uint8Array(Math.min(2048, end - i * 2048) * 512);
      for (const [n, d] of by.get(i) || []) piece.set(d, n * 512);
      yield piece;
    }
  }
  imageSize(first, count) {       // how long that image would be, without making it
    let last = first - 1;
    for (const [n, d] of this.sectors) if (n > last && n < first + count && d.some(b => b)) last = n;
    return (last + 1 - first) * 512;
  }
  open(image, first = 0, count = ALL) {         // an image in place of a part of the card, or of all of it
    for (const n of [...this.sectors.keys()]) if (n >= first && n < first + count) this.sectors.delete(n);
    this.more(image, first, count);
    this.power();
  }
  more(image, first, count = ALL) {             // the bytes of an image, from sector first on
    for (let n = 0; n * 512 < image.length && n < count; n++) {
      const d = image.subarray(n * 512, n * 512 + 512);
      if (d.some(b => b)) { const s = new Uint8Array(512); s.set(d); this.sectors.set(first + n, s); }
    }
  }
  sector(n) { if (!this.sectors.has(n)) this.sectors.set(n, new Uint8Array(512)); return this.sectors.get(n); }
  // Our own files are in folders, one for each kind. This is the list of banks/shared/folders.asm: the name, and the high byte of the sector where
  // it starts. An ending says which folder a file goes in. One that says nothing goes in `here`
  static folderOf(name, here = 'TXT') {
    const end = (/\.([^.]*)/.exec(name) || ['', ''])[1].toUpperCase();
    if (/^PET.*\.(ROM|SYS)$/i.test(name)) return 'PET';          // what makes the 6502 a PET, and a PET's own ROMs
    return end[0] === 'Z' ? 'Z' : { FS: 'FTH', FB: 'FTH', '4TH': 'FTH', SAV: 'Z', ROM: 'P', IM: 'ST', PRG: 'PET', RV: 'C', H: 'C', ST2: 'ELF' }[end] || (end in Card.FOLDERS && end !== 'TXT' ? end : here);
  }
  static at(folder) { return Card.FOLDERS[folder] * 65536; }
  ours(folder = 'B8S') { const s = this.sectors.get(Card.at(folder)); return !!s && s[0] === 0x42 && s[1] === 0x31; }
  format() {                            // a new card of ours. What CP/M has on it stays
    const them = new Set(Object.values(Card.FOLDERS));
    for (const n of [...this.sectors.keys()]) if (them.has(n >> 16)) this.sectors.delete(n);
    for (const folder in Card.FOLDERS) this.sector(Card.at(folder)).set([0x42, 0x31]);
    this.power();
  }
  files(folder) {                       // [{folder, n, name, length}] of one folder, or of them all
    if (!folder) return Object.keys(Card.FOLDERS).flatMap(f => this.files(f));
    const out = [];
    for (let n = 1; n < 256; n++) {
      const s = this.sectors.get(Card.at(folder) + (n >> 4)), at = (n & 15) * 16;
      if (!s || !s[at]) continue;
      let name = '';
      for (let i = 0; i < 13 && s[at + i]; i++) name += String.fromCharCode(s[at + i]);
      out.push({ folder, n, name, length: s[at + 13] | s[at + 14] << 8 | s[at + 15] << 16 });      // (the third byte: a story can be 128K)
    }
    return out;
  }
  // With no folder given: the one that the name's ending says, and then the others
  find(name, folder) {
    const all = this.files(folder).filter(f => f.name === name);
    return all.find(f => f.folder === Card.folderOf(name)) || all[0];
  }
  read(name, folder) {
    const f = this.find(name, folder);
    if (!f) return null;
    const out = new Uint8Array(f.length);
    for (let k = 0; k * 512 < f.length; k++) out.set((this.sectors.get(Card.at(f.folder) + f.n * 256 + k) || new Uint8Array(512)).slice(0, f.length - k * 512), k * 512);
    return out;
  }
  write(name, data, folder = Card.folderOf(name)) {     // in place of one of that name, if there is one. Returns what is wrong, or ''
    if (!name || name.length > 12 || /[^\x20-\x7e]/.test(name)) return 'A name is 1 to 12 characters.';
    if (data.length > 131072) return 'A file is 131,072 bytes at the most.';
    const files = this.files(folder), used = new Set(files.map(f => f.n));
    let n = (files.find(f => f.name === name) || {}).n;
    for (let i = 1; !n && i < 256; i++) if (!used.has(i)) n = i;
    if (!n) return `The folder ${folder} is full: 255 files.`;
    for (let k = 0; k * 512 <= data.length && k < 256; k++) {   // a 0 follows the file's last byte, if there is room for one
      const s = new Uint8Array(512); s.set(data.slice(k * 512, k * 512 + 512));
      this.sectors.set(Card.at(folder) + n * 256 + k, s);
    }
    const e = new Uint8Array(16);
    for (let i = 0; i < name.length; i++) e[i] = name.charCodeAt(i);
    e[13] = data.length & 255; e[14] = data.length >> 8 & 255; e[15] = data.length >> 16;
    this.sector(Card.at(folder) + (n >> 4)).set(e, (n & 15) * 16);
    return '';
  }
  remove(name, folder) {
    const f = this.find(name, folder);
    if (f) { const s = this.sector(Card.at(f.folder) + (f.n >> 4)), at = (f.n & 15) * 16; s[at] = 0; s[at + 15] = 0; }      // (B8Script and BASIC do not store the third byte of a length)
  }

  // ---- CP/M's sixteen drives, as docs/cpm.md lays them out. tools/card.py does the same, and
  //      tools/test_simulator.py holds the two together. A drive is d, 0 to 15. And -1 is the one of CP/M-65, the CP/M for the
  //      6502 in ROM bank 11, which begins one drive's length before A: and has other numbers: see form(). A file of
  //      another user area than 0 has its number in front of its name, 3:WS.COM, and nothing else is
  //      said about areas. A file is whole records of 128 bytes
  hasCpm() { const s = this.sectors.get(CPM_FIRST); return !!s && s[0] === 0xC3; }     // CP/M starts with a jump
  has65() { const s = this.sectors.get(CPM_FIRST - DRIVE_SECTORS); return !!s && s[0] === 0x4C; }        // and so does CP/M-65, with a 6502's
  form(d) { return d < 0 ? CPM65_FORM : CPM_FORM; }
  dirAt(d) { return CPM_FIRST + d * DRIVE_SECTORS + 64; }       // a drive's directory, after the track that is kept back
  bytes(n, count) {                     // so many sectors from n on
    const out = new Uint8Array(count * 512);
    for (let i = 0; i < count; i++) { const s = this.sectors.get(n + i); if (s) out.set(s, i * 512); }
    return out;
  }
  store(n, data) {                      // bytes from sector n on: the last sector is filled out with zeros
    for (let i = 0; i * 512 < data.length; i++) {
      const s = new Uint8Array(512); s.set(data.subarray(i * 512, i * 512 + 512));
      this.sectors.set(n + i, s);
    }
  }
  cpmFormatted(d) {                     // has it a directory? An entry starts with a user's number, or $E5 for none
    const dir = this.bytes(this.dirAt(d), this.form(d).dir / 512);
    if (!dir.some(b => b)) return false;
    for (let i = 0; i < dir.length; i += 32) if (dir[i] !== 0xE5 && dir[i] >= 32) return false;
    return true;
  }
  cpmFormat(d) { this.store(this.dirAt(d), new Uint8Array(this.form(d).dir).fill(0xE5)); }
  static cpmName(name) {                // a name as CP/M keeps it: 8 characters and 3, in capitals. Or null
    const [stem, kind = '', more] = name.toUpperCase().split('.');
    if (more !== undefined || !stem || stem.length > 8 || kind.length > 3 || /[^\x21-\x7e]|[<>.,;:=?*[\]]/.test(stem + kind)) return null;
    return stem.padEnd(8) + kind.padEnd(3);
  }
  static cpmArea(name) {                // [its user area, the name without it]
    const with_ = /^(\d+):(.*)$/.exec(name);
    return with_ ? [+with_[1], with_[2]] : [0, name];
  }
  cpmEntries(d, user = 0) {             // [{at, user, name, extent, records, blocks, marks}] for that user area, or for all if it is null, and the directory itself
    const { dir: size, entry } = this.form(d), dir = this.bytes(this.dirAt(d), size / 512), out = [];
    for (let at = 0; at < size; at += 32) {
      if (user === null ? dir[at] > 15 : dir[at] !== user) continue;
      let name = '', marks = 0;         // marks: the top bits of the name's letters. STAT's $R/O and $SYS are two of them
      for (let i = 1; i < 12; i++) { name += String.fromCharCode(dir[at + i] & 127); marks |= dir[at + i] >> 7 << i; }
      const extent = (dir[at + 14] & 63) * 32 + (dir[at + 12] & 31), blocks = [];      // an entry holds some extents of 16K: eight, or one
      for (let i = 16; i < 32; i += 2) if (dir[at + i] | dir[at + i + 1]) blocks.push(dir[at + i] | dir[at + i + 1] << 8);
      out.push({ at, user: dir[at], marks, name, extent, records: (extent & entry / 128 - 1) * 128 + dir[at + 15], blocks });
    }
    return { dir, entries: out };
  }
  cpmFiles(d) {                         // [{name, length, marks}], area by area and by name
    const files = new Map(), marks = {};
    for (const e of this.cpmEntries(d, null).entries) {
      const name = (e.user ? e.user + ':' : '') + e.name.slice(0, 8).trimEnd() + (e.name.slice(8).trimEnd() ? '.' + e.name.slice(8).trimEnd() : '');
      files.set(name, Math.max(files.get(name) || 0, Math.floor(e.extent * 128 / this.form(d).entry) * this.form(d).entry * 128 + e.records * 128)); marks[name] = e.marks;
    }
    const area = f => Card.cpmArea(f.name)[0];
    return [...files].map(([name, length]) => ({ name, length, marks: marks[name] })).sort((a, b) => area(a) - area(b) || (a.name < b.name ? -1 : 1));
  }
  cpmFree(d) {                          // {blocks, entries} that are free
    const { dir } = this.cpmEntries(d), used = new Set();
    let free = 0;
    for (let at = 0; at < dir.length; at += 32) {
      if (dir[at] === 0xE5) { free++; continue; }
      for (let i = 16; i < 32; i += 2) used.add(dir[at + i] | dir[at + i + 1] << 8);
    }
    const { first, blocks } = this.form(d);
    for (let b = 0; b < first; b++) used.delete(b);      // (the directory's own)
    return { blocks: blocks - first - used.size, entries: free, used };
  }
  cpmRead(d, name) {                    // the file's records, or null
    const [user, plain] = Card.cpmArea(name), want = Card.cpmName(plain), parts = this.cpmEntries(d, user).entries.filter(e => e.name === want).sort((a, b) => a.extent - b.extent);
    if (!want || !parts.length) return null;
    const out = [], { block } = this.form(d);
    for (const e of parts) {
      const data = new Uint8Array(e.blocks.length * block);
      e.blocks.forEach((b, i) => data.set(this.bytes(this.dirAt(d) + b * block / 512, block / 512), i * block));
      out.push(data.subarray(0, e.records * 128));
    }
    const all = new Uint8Array(out.reduce((n, p) => n + p.length, 0));
    out.reduce((at, p) => (all.set(p, at), at + p.length), 0);
    return all;
  }
  cpmRemove(d, name) {
    const [user, plain] = Card.cpmArea(name), want = Card.cpmName(plain), { dir, entries } = this.cpmEntries(d, user);
    for (const e of entries) if (e.name === want) dir[e.at] = 0xE5;
    this.store(this.dirAt(d), dir);
  }
  cpmWrite(d, name, data, marks = 0) {  // whole records, in place of a file of that name. Returns what is wrong, or ''
    const [user, plain] = Card.cpmArea(name), want = Card.cpmName(plain), letter = Card.drive(d), { block, blocks, first, entry } = this.form(d);
    if (!want || user > 15) return `${name} is not a name for CP/M: 8 characters, a dot, and 3.`;
    this.cpmRemove(d, name);
    const { dir } = this.cpmEntries(d), { used } = this.cpmFree(d), slots = [], free = [];
    for (let at = 0; at < dir.length; at += 32) if (dir[at] === 0xE5) slots.push(at);
    for (let b = first; b < blocks; b++) if (!used.has(b)) free.push(b);
    const records = data.length >> 7, need = Math.max(1, Math.ceil(records / entry));    // an entry holds so many records: 1,024 are 128K
    if (need > slots.length) return `The directory of ${letter}: is full.`;
    if (Math.ceil(data.length / block) > free.length) return `Drive ${letter}: is full.`;
    for (let i = 0; i < need; i++) {
      const n = Math.min(entry, records - entry * i), extent = entry / 128 * i + (Math.max(0, n - 1) >> 7), at = slots[i];
      dir.fill(0, at, at + 32); dir[at] = user;
      for (let k = 0; k < 11; k++) dir[at + 1 + k] = want.charCodeAt(k) | (marks >> k + 1 & 1) << 7;
      dir[at + 12] = extent & 31; dir[at + 14] = extent >> 5; dir[at + 15] = n - 128 * (Math.max(0, n - 1) >> 7);
      for (let j = 0; j * block / 128 < n; j++) {
        const b = free.shift(), part = new Uint8Array(block), from = entry * i * 128 + j * block;
        part.set(data.subarray(from, from + block));
        this.store(this.dirAt(d) + b * block / 512, part);
        dir[at + 16 + 2 * j] = b & 255; dir[at + 17 + 2 * j] = b >> 8;
      }
    }
    this.store(this.dirAt(d), dir);
    return '';
  }
  // A file from a PC, and back. A text gets CR LF for every line end and is filled out with Ctrl-Z,
  // which is how CP/M marks its end, and comes off the drive without that. Anything else is filled
  // out with zeros, and comes off as whole records
  // Is it a text? Its name has to say so, and what is in it: a .LIB can be a C compiler's, and WordStar's .DOC has marks of its own.
  // tools/card.py has the same rule, and says more: is_text
  static cpmText(name, data) {
    if (!/\.(B8S|BAS|TXT|LSP|ASM|HEX|SUB|PRN|LIB|DOC|C|H|PAS|MAC|Z80|FOR|ALG)$/i.test(name)) return false;
    const end = data.indexOf(26), text = end < 0 ? data : data.subarray(0, end), rest = end < 0 ? [] : data.subarray(end + 1);
    if (text.some(c => c < 32 && c !== 27 && (c < 7 || c > 13)) || rest.length >= 128 && rest.some(c => c !== 26 && c !== 0)) return false;
    try { new TextDecoder('utf-8', { fatal: true }).decode(text); return true; } catch { return false; }
  }
  static drive(d) { return d < 0 ? 'CPM65' : LETTERS[d]; }      // what a drive is called
  // Is a .COM for the 6502? Then its header says so: a JMP to the BDOS at its fifth byte, with no address yet, and before that how long it is. tools/cpm65.py has the same
  static is6502(name, data) { return /\.COM$/i.test(name) && data.length > 7 && data[4] === 0x4C && !data[5] && !data[6] && (data[2] | data[3] << 8) < data.length + 128; }
  cpmAdd(d, name, data) {
    if (/\.COM$/i.test(name) && Card.is6502(name, data) !== d < 0) return d < 0 ? "It is a program for an 8080 or a Z80, and this is a 6502. ROM bank 9 has the CP/M for it." : "It is a program for CP/M-65, and that is a 6502's: ROM bank 11.";
    const text = Card.cpmText(name, data);
    if (text) {
      const end = data.indexOf(26), out = [];
      const from = end < 0 ? data : data.subarray(0, end);
      for (let i = 0; i < from.length; i++) {
        if (from[i] === 13) { out.push(13, 10); if (from[i + 1] === 10) i++; }
        else if (from[i] === 10) out.push(13, 10);
        else out.push(from[i]);
      }
      data = Uint8Array.from(out);
    }
    const whole = new Uint8Array(Math.ceil(data.length / 128) * 128).fill(text ? 26 : 0);
    whole.set(data);
    return this.cpmWrite(d, name, whole);
  }
  cpmTake(d, name) {
    const data = this.cpmRead(d, name);
    if (!data || !Card.cpmText(name, data)) return data;
    const end = data.indexOf(26);
    return end < 0 ? data : data.subarray(0, end);
  }

  // ---- the p-System's volumes, as docs/sd-card.md lays them out: unit u is 4, 5, 9, 10, 11 or 12.
  //      tools/psystem.py does the same, and tools/test_simulator.py holds the two together
  volAt(u) { return VOL_FIRST + UNITS.indexOf(u) * VOL_SECTORS; }
  volThere(u) {
    const d = this.bytes(this.volAt(u) + 2, 1);
    return !d[0] && !d[1] && (d[2] === 6 || d[2] === 10) && !d[3] && !(d[4] & 15) && d[6] > 0 && d[6] < 8 && d[16] <= 77;
  }
  vol(u) {                              // {dir, name, blocks, free, files: [{name, length, from, to, entry}]}
    const dir = this.bytes(this.volAt(u) + 2, 4), word = at => dir[at] | dir[at + 1] << 8, files = [];
    const text = at => String.fromCharCode(...dir.subarray(at + 1, at + 1 + Math.min(dir[at], 15)));
    for (let i = 1; i <= dir[16]; i++) {
      const at = i * 26, from = word(at), to = word(at + 2);
      files.push({ name: text(at + 6), length: (to - from - 1) * 512 + word(at + 22), from, to, entry: dir.slice(at, at + 26) });
    }
    const first = word(2), blocks = word(14);
    return { dir, name: text(6), first, blocks, free: blocks - first - files.reduce((n, f) => n + f.to - f.from, 0), files };
  }
  volStore(u, dir, files) {
    dir.fill(0, 26); dir[16] = files.length; dir[17] = 0;
    files.forEach((f, i) => dir.set(f.entry, 26 * (i + 1)));
    this.store(this.volAt(u) + 2, dir);
  }
  static volDate() { const t = new Date(), w = t.getMonth() + 1 | t.getDate() << 4 | t.getFullYear() % 100 << 9; return [w & 255, w >> 8]; }
  volFormat(u, name, blocks = 4096) {
    const dir = new Uint8Array(2048), at = this.volAt(u);
    for (const n of [...this.sectors.keys()]) if (n >= at && n < at + VOL_SECTORS) this.sectors.delete(n);
    dir[2] = 6; dir[6] = name.length;
    for (let i = 0; i < name.length; i++) dir[7 + i] = name.charCodeAt(i);
    dir.set([blocks & 255, blocks >> 8], 14); dir.set(Card.volDate(), 20);
    this.volStore(u, dir, []);
  }
  volRemove(u, name) { const v = this.vol(u); this.volStore(u, v.dir, v.files.filter(f => f.name !== name)); }
  volWrite(u, name, data) {             // in the smallest gap that has room, in place of a file of that name. Returns what is wrong, or ''
    if (!/^[!-~]{1,15}$/.test(name) || /[:,=$?#*[]/.test(name)) return 'A name is 1 to 15 letters, digits and dots.';
    const v = this.vol(u), files = v.files.filter(f => f.name !== name), need = Math.max(1, Math.ceil(data.length / 512));
    if (files.length === 77) return `Volume ${v.name}: has 77 files, and no volume has more.`;
    let best = -1, room = Infinity, from = 0;
    for (let i = 0; i <= files.length; i++) {
      const a = i ? files[i - 1].to : v.first, size = (i < files.length ? files[i].from : v.blocks) - a;
      if (size >= need && size < room) { best = i; room = size; from = a; }
    }
    if (best < 0) return `Volume ${v.name}: has no room for it in one piece: K(runch it, in the filer.`;
    const entry = new Uint8Array(26), last = data.length - (need - 1) * 512, system = /^SYSTEM\.(PASCAL|COMPILER|EDITOR|FILER|LINKER|ASSMBLER|LIBRARY|STARTUP)$/;
    const kind = system.test(name) ? 2 : { CODE: 2, TEXT: 3, INFO: 4, GRAF: 6, FOTO: 7 }[(/\.([A-Z]+)$/.exec(name) || [])[1]] || 5;
    entry.set([from & 255, from >> 8, from + need & 255, from + need >> 8, kind, 0, name.length]);
    for (let i = 0; i < name.length; i++) entry[7 + i] = name.charCodeAt(i);
    entry.set([last & 255, last >> 8, ...Card.volDate()], 22);
    this.store(this.volAt(u) + from, data.length ? data : new Uint8Array(1));
    files.splice(best, 0, { entry });
    this.volStore(u, v.dir, files);
    return '';
  }
  // A PC's text as the p-System keeps it: two blocks for the editor, and then pages of two blocks that no line runs over
  static volName(name) { return name.toUpperCase().replace(/\.(PAS|TXT)$/, '.TEXT'); }
  volAdd(u, name, data) {
    name = Card.volName(name);
    if (!/\.TEXT$/.test(name)) return this.volWrite(u, name, data);
    let text = '';
    for (const b of data) text += String.fromCharCode(b);
    const lines = text.replace(/\r\n?/g, '\n').split('\n'), out = new Array(1024).fill(0);
    if (lines[lines.length - 1] === '') lines.pop();
    let page = [];
    const full = () => { while (page.length < 1024) page.push(0); for (const b of page) out.push(b); page = []; };
    for (let line of lines) {
      for (let at; (at = line.indexOf('\t')) >= 0;) line = line.slice(0, at) + ' '.repeat(8 - at % 8) + line.slice(at + 1);
      const blanks = Math.min(200, /^ */.exec(line)[0].length);
      const bytes = [...(blanks > 1 ? [16, 32 + blanks] : blanks ? [32] : []), ...[...line.slice(blanks)].map(c => c.charCodeAt(0)), 13];
      if (bytes.length > 1023) return 'A line of it is too long: 1,000 characters are the most.';
      if (page.length + bytes.length > 1023) full();
      page.push(...bytes);
    }
    full();
    return this.volWrite(u, name, Uint8Array.from(out));
  }
  volTake(u, name) {
    const f = this.vol(u).files.find(f => f.name === name);
    if (!f) return null;
    const data = this.bytes(this.volAt(u) + f.from, f.to - f.from).subarray(0, f.length), out = [];
    if (!/\.TEXT$/.test(name)) return data;
    for (let i = 1024; i < data.length; i++) {
      if (data[i] === 16 && i % 1024 < 1023 && i + 1 < data.length) for (let n = data[++i]; n > 32; n--) out.push(32);
      else if (data[i]) out.push(data[i] === 13 ? 10 : data[i]);
    }
    return Uint8Array.from(out);
  }

  // ---- the PDP-11's four RK05 drives, as tools/rk05.py has them: 4,872 sectors each, and 8,192 from one drive to the next
  rkAt(d) { return RK_FIRST + d * 8192; }
  // ---- and the PDP-8's two, as tools/os8.py has them: 6,496 sectors each
  os8At(d) { return OS8_FIRST + d * 8192; }

  // ---- FLEX's four drives, for the 6809's ROM: drive d, 0 to 3, is 32,768 sectors from FLEX_FIRST + d x 32,768, and
  //      holds a disk's image as it is, two of FLEX's sectors in each of the card's. tools/flexdisk.py does the same,
  //      and tools/test_simulator.py holds the two together
  flexAt(d) { return FLEX_FIRST + d * FLEX_SECTORS; }
  flexDisk(d) {                         // the disk on drive d as a FlexDisk, or null if there is none
    const sir = this.bytes(this.flexAt(d) + 1, 1);    // track 0's sector 3, the SIR, is the first half of the card's second sector
    if (!sir[38] || !sir[39]) return null;
    const length = (sir[38] + 1) * sir[39] * 256;
    try { return new FlexDisk(this.bytes(this.flexAt(d), Math.ceil(length / 512)).subarray(0, length)); } catch (e) { return null; }
  }
  flexPut(d, image) {                   // an image on to drive d, as it is. What the drive had after it is cleared
    const first = this.flexAt(d);
    for (const n of [...this.sectors.keys()]) if (n >= first && n < first + FLEX_SECTORS) this.sectors.delete(n);
    this.store(first, image);
    for (let n = first; n < first + Math.ceil(image.length / 512); n++) if (!this.sectors.get(n).some(b => b)) this.sectors.delete(n);
  }
}
// A FLEX disk's image, as tools/flexdisk.py reads and writes one: its docstring says how a FLEX disk is laid out.
// Sectors are 256 bytes, tracks count from 0 and sectors from 1; the System Information Record is track 0's sector 3,
// and the directory begins at its sector 5. Every sector after the boot program begins with the next one's track and
// sector, and its own number in its file
class FlexDisk {
  constructor(data) {
    this.d = Uint8Array.from(data);
    if (this.d.length < 6 * 256) throw new Error('it is too short to be a FLEX disk.');
    const sir = this.sir();
    this.tracks = sir[38] + 1; this.sectors = sir[39];
    if (!sir[38] || !this.sectors) throw new Error('it has no numbers of tracks and sectors where a FLEX disk has them.');
    const whole = this.tracks * this.sectors, have = this.d.length >> 8;
    this.track0 = have < whole && whole - have < this.sectors ? this.sectors - (whole - have) : this.sectors;    // track 0 may be shorter
    if (this.track0 < 5) throw new Error('its track 0 is too short.');
  }
  static fresh(tracks = 80, sectors = 72, name = 'VMH11', date = FlexDisk.today()) {     // as NEWDISK leaves one
    const d = new Uint8Array(tracks * sectors * 256), at = (t, s) => (t * sectors + s - 1) * 256;
    for (let s = 5; s < sectors; s++) d[at(0, s) + 1] = s + 1;          // the directory: the rest of track 0, in a chain
    for (let t = 1; t < tracks; t++) for (let s = 1; s <= sectors; s++) {      // the free chain: every other sector
      const next = s < sectors ? [t, s + 1] : t + 1 < tracks ? [t + 1, 1] : [0, 0];
      d[at(t, s)] = next[0]; d[at(t, s) + 1] = next[1];
    }
    const sir = d.subarray(512, 768), free = (tracks - 1) * sectors;
    sir.set(FlexDisk.bytes(name.toUpperCase().slice(0, 11)), 16);
    sir.set([0, 1, 1, 1, tracks - 1, sectors, free >> 8, free & 255, ...date, tracks - 1, sectors], 27);
    return new FlexDisk(d);
  }
  static bytes(text) { return Uint8Array.from(text, ch => ch.charCodeAt(0) & 255); }
  static today() { const t = new Date(); return [t.getMonth() + 1, t.getDate(), t.getFullYear() % 100]; }
  plain() {                             // every track as long as the others: the ROM needs that. A short track 0 is filled out with zeros
    if (this.track0 === this.sectors) return this.d;
    const out = new Uint8Array(this.tracks * this.sectors * 256), short = this.track0 * 256;
    out.set(this.d.subarray(0, short)); out.set(this.d.subarray(short), this.sectors * 256);
    return out;
  }
  sir() { return this.d.subarray(512, 768); }
  get name() { return String.fromCharCode(...this.sir().subarray(16, 27)).replace(/\0+$/, ''); }
  get number() { const s = this.sir(); return s[27] << 8 | s[28]; }
  get free() { const s = this.sir(); return s[33] << 8 | s[34]; }
  at(t, s) {                            // where in the image a sector begins
    if (t >= this.tracks || s < 1 || s > (t ? this.sectors : this.track0)) throw new Error(`there is no track ${t}, sector ${s} on it.`);
    const n = t ? this.track0 + (t - 1) * this.sectors + s - 1 : s - 1;
    if ((n + 1) * 256 > this.d.length) throw new Error(`the image ends before track ${t}, sector ${s}.`);
    return n * 256;
  }
  chain(t, s) {                         // [[track, sector]] of a chain, from the one given to the last
    const seen = [], been = new Set();
    while (t || s) {
      if (been.has(t * 256 + s)) throw new Error(`a chain goes round at track ${t}, sector ${s}.`);
      been.add(t * 256 + s); seen.push([t, s]);
      const at = this.at(t, s); [t, s] = [this.d[at], this.d[at + 1]];
    }
    return seen;
  }
  entries() {                           // where every place in the directory is in the image, in order
    const out = [];
    for (const [t, s] of this.chain(0, 5)) for (let i = 0; i < 10; i++) out.push(this.at(t, s) + 16 + i * 24);
    return out;
  }
  files() {                             // [{name, at, start, end, sectors, random, date, length}], in the directory's order
    const out = [], d = this.d, text = (a, n) => String.fromCharCode(...d.subarray(a, a + n)).replace(/\0+$/, '');
    for (const at of this.entries()) {
      if (!d[at]) break;                // never used: nothing comes after it
      if (d[at] & 0x80) continue;       // deleted
      const sectors = d[at + 17] << 8 | d[at + 18];
      out.push({ name: text(at, 8) + '.' + text(at + 8, 3), at, start: [d[at + 13], d[at + 14]], end: [d[at + 15], d[at + 16]], sectors,
                 random: d[at + 19], date: [d[at + 21], d[at + 22], d[at + 23]], length: (sectors - (d[at + 19] ? 2 : 0)) * 252 });
    }
    return out;
  }
  find(name) { return this.files().find(f => f.name === name.toUpperCase()); }
  read(name) {                          // a file's bytes, as they are in its sectors: the last sector whole
    const f = this.find(name);
    if (!f) return null;
    const chain = this.chain(...f.start).slice(f.random ? 2 : 0), out = new Uint8Array(chain.length * 252);
    chain.forEach(([t, s], i) => out.set(this.d.subarray(this.at(t, s) + 4, this.at(t, s) + 256), i * 252));
    return out;
  }
  take(count) {                         // sectors off the front of the free chain
    const sir = this.sir(), got = [];
    let [t, s] = [sir[29], sir[30]];
    for (let i = 0; i < count; i++) { got.push([t, s]); const at = this.at(t, s); [t, s] = [this.d[at], this.d[at + 1]]; }
    const left = this.free - count;
    if (left) sir.set([t, s], 29); else sir.set([0, 0, 0, 0], 29);
    sir.set([left >> 8, left & 255], 33);
    return got;
  }
  write(name, data, date = FlexDisk.today()) {  // in place of one of that name. Returns what is wrong, or ''
    const [base, ext = ''] = name.toUpperCase().split('.');
    if (!/^[A-Z][A-Z0-9_-]{0,7}$/.test(base) || !/^[A-Z0-9_-]{0,3}$/.test(ext) || name.split('.').length > 2)
      return 'A FLEX name is a letter and up to seven more letters, digits, - or _, then a dot and up to three.';
    const old = this.find(name), count = Math.max(1, Math.ceil(data.length / 252));
    if (count > this.free + (old ? old.sectors : 0)) return `The disk is full: the file needs ${count} sectors, and ${this.free} are free.`;
    if (old) this.remove(name);
    const slot = this.entries().find(at => !this.d[at] || this.d[at] & 0x80);
    if (slot === undefined) return 'The directory is full.';      // (FLEX itself would make it longer. This does not.)
    const got = this.take(count);
    got.forEach(([t, s], i) => {
      const at = this.at(t, s), next = got[i + 1] || [0, 0];
      this.d.fill(0, at, at + 256);
      this.d.set([...next, i + 1 >> 8, i + 1 & 255], at);
      this.d.set(data.subarray(i * 252, i * 252 + 252), at + 4);
    });
    const e = new Uint8Array(24);
    e.set(FlexDisk.bytes(base)); e.set(FlexDisk.bytes(ext), 8);
    e.set([...got[0], ...got[got.length - 1], count >> 8, count & 255, 0, 0, ...date], 13);
    this.d.set(e, slot);
    return '';
  }
  remove(name) {                        // its sectors go to the end of the free chain, as FLEX does it
    const f = this.find(name), sir = this.sir();
    if (!f) return;
    if (this.free) this.d.set(f.start, this.at(sir[31], sir[32])); else sir.set(f.start, 29);
    sir.set(f.end, 31);
    const left = this.free + f.sectors;
    sir.set([left >> 8, left & 255], 33);
    this.d[f.at] = 0xFF;                // FLEX marks a deleted name: its first byte is $FF
  }
  // A text from a PC, and back: FLEX ends a line with CR, packs spaces as 9 and a count, and fills the last sector with zeros
  static text(name) { return /\.(TXT|ASM|BAS|B8S|DOC|TEX)$/i.test(name); }
  add(name, data, date) {
    if (FlexDisk.text(name)) {          // a line ends with CR alone
      const out = [];
      for (let i = 0; i < data.length; i++) if (data[i] === 10) { if (data[i - 1] !== 13) out.push(13); } else out.push(data[i]);
      data = Uint8Array.from(out);
    }
    return this.write(name, data, date);
  }
  takeOff(name) {
    const data = this.read(name);
    if (!data || !FlexDisk.text(name)) return data;
    const out = [];
    for (let i = 0; i < data.length; i++) {
      if (data[i] === 9 && i + 1 < data.length) for (let n = data[++i]; n; n--) out.push(32);
      else if (data[i] === 13) out.push(10);
      else if (data[i]) out.push(data[i]);
    }
    return Uint8Array.from(out);
  }
}
// The volumes are in the page as deflate made them small (RFC 1951): this makes them whole again
function inflate(data) {
  const out = [];
  let at = 0;                           // a bit's number
  const bits = n => { let v = 0; for (let i = 0; i < n; i++, at++) v |= (data[at >> 3] >> (at & 7) & 1) << i; return v; };
  const tree = lengths => {             // the codes of each length are numbers in a row, and so are those that they stand for
    const count = new Array(16).fill(0), next = [0], signs = [];
    for (const n of lengths) if (n) count[n]++;
    for (let n = 1; n < 16; n++) next[n] = next[n - 1] + count[n - 1];
    lengths.forEach((n, s) => { if (n) signs[next[n]++] = s; });
    return () => { for (let n = 1, code = 0, first = 0, i = 0; n < 16; n++) {
      code = code << 1 | bits(1); first <<= 1;
      if (code - first < count[n]) return signs[i + code - first];
      i += count[n]; first += count[n];
    } };
  };
  for (let last = 0; !last;) {
    last = bits(1);
    const kind = bits(2);
    if (!kind) {                        // as it was
      at = at + 7 & ~7;
      for (let n = bits(16), x = bits(16); n; n--) out.push(bits(8));
      continue;
    }
    let sign, far;
    if (kind === 1) {
      sign = tree(Array.from({ length: 288 }, (_, i) => i < 144 ? 8 : i < 256 ? 9 : i < 280 ? 7 : 8)); far = tree(new Array(30).fill(5));
    } else {
      const signs = bits(5) + 257, fars = bits(5) + 1, n = bits(4) + 4, order = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15];
      const small = new Array(19).fill(0), all = [];
      for (let i = 0; i < n; i++) small[order[i]] = bits(3);
      const next = tree(small);
      while (all.length < signs + fars) {
        const s = next();
        if (s < 16) all.push(s);
        else { const what = s === 16 ? all[all.length - 1] : 0; for (let k = s === 16 ? 3 + bits(2) : s === 17 ? 3 + bits(3) : 11 + bits(7); k; k--) all.push(what); }
      }
      sign = tree(all.slice(0, signs)); far = tree(all.slice(signs));
    }
    for (let s; (s = sign()) !== 256;) {
      if (s < 256) { out.push(s); continue; }
      s -= 257;                         // a piece that was there before: how long, and how far back
      let e = s < 8 ? 0 : (s >> 2) - 1, n = s === 28 ? 258 : s < 8 ? s + 3 : ((4 + (s & 3)) << e) + 3 + bits(e);
      const d = far(); e = d < 4 ? 0 : (d >> 1) - 1;
      const back = d < 4 ? d + 1 : ((2 + (d & 1)) << e) + 1 + bits(e);
      for (; n; n--) out.push(out[out.length - back]);
    }
  }
  return Uint8Array.from(out);
}
/* Faults to practise on with the test ROM: the page's list has them. Each is one broken thing on the
   board, and what the machine then does. at: the address that RAM gets. get: the byte that comes from
   RAM. from and to: a byte from the UART, and one to it. This machine has no wires to break, so
   these are only the ones that can be said so simply. tools/bench.py can break any wire there is. */
const FAULTS = [
  { id: 'a9', what: "RAM's A9, U10 pin 26, makes no contact: a bad joint, or a leg bent under the socket.", at: a => a & ~0x200 },
  { id: 'a13', what: "RAM's A13, U10 pin 28, makes no contact.", at: a => a & ~0x2000 },
  { id: 'join', what: "RAM's A5 and A6, U10 pins 7 and 6, are joined by solder. Low wins, so each is low unless both are high.", at: a => (a & 0x60) === 0x60 ? a : a & ~0x60 },
  { id: 'd3', what: "RAM's D3, U10 pin 17, makes no contact.", get: d => d & ~8 },
  { id: 'noram', what: "RAM is not in its socket, or its /OE, U10 pin 24, makes no contact: nothing answers, and the bus keeps the byte that was on it last.", get: (d, a) => a & 0xFF },
  { id: 'cell', what: 'One bit of one byte of RAM is bad. The chip, U10, has to go.', get: (d, a) => a === 0x5A3C ? d | 0x10 : d },
  { id: 'rd', what: "The UART's /RD, U11 pin 24, makes no contact: it can be written to, and never answers.", from: (d, r) => 0xF8 | r },
  { id: 'fifo', what: 'The UART has no FIFOs that work: an old 16450, or a bad 16550, is in the socket of U11. So of 16 letters sent at once, all but two are lost.', to: (d, r) => r === 2 ? 0 : d },
  { id: 'sout', what: "The UART's line out, U11 pin 13, does not get to J2, or the cable's two wires are swapped. The machine is well: a probe on PC8 to PC13 says $07.", mute: true },
];
Machine.prototype.breakIt = function (id) {     // no id: mend it
  const f = FAULTS.find(x => x.id === id) || {};
  this.whole = this.whole || this.ram;
  this.ram = this.whole;
  if (f.at || f.get) {
    const at = f.at || (a => a), get = f.get || (d => d);
    this.ram = new Proxy(this.whole, { get: (ram, a) => get(ram[at(+a)], +a), set: (ram, a, d) => { ram[at(+a)] = d; return true; } });
  }
  for (const name of ['uartRead', 'uartWrite', 'say']) delete this[name];
  if (f.from) this.uartRead = r => f.from(Machine.prototype.uartRead.call(this, r), r);
  if (f.to) this.uartWrite = (r, d) => Machine.prototype.uartWrite.call(this, r, f.to(d, r));
  if (f.mute) this.say = () => {};
};

Card.FOLDERS = { B8S: 0x00, BAS: 0x10, LSP: 0x11, FTH: 0x12, PL: 0x13, Z: 0x14, CH8: 0x15, PTP: 0x16, A1: 0x17, TXT: 0x18, P: 0x19, ST: 0x1A, C: 0x1B, PET: 0x1C, ELF: 0x1D };
const ALL = 30 * 65536;                         // the sectors that anything here uses: 960 MB, up to the end of the last folder
const CPM_FIRST = 8 * 65536, DRIVE_SECTORS = 16384, CPM_BLOCK = 16384, CPM_BLOCKS = 510;        // from 256 MB on: 16 drives of 8 MB
// dir: the directory's bytes. first: the first block that is not the directory's. entry: how many records of 128 bytes an entry names
const CPM_FORM = { block: CPM_BLOCK, blocks: CPM_BLOCKS, dir: 16384, first: 1, entry: 1024 }, CPM65_FORM = { block: 2048, blocks: 2040, dir: 8192, first: 4, entry: 128 };
const LETTERS = 'ABCDEFGHIJKLMNOP';
const UNITS = [4, 5, 9, 10, 11, 12], VOL_FIRST = 131072, VOL_SECTORS = 32768;   // and from 64 MB on the p-System's six volumes, 16 MB for each
const FLEX_FIRST = 327680, FLEX_SECTORS = 32768;      // and from 160 MB on FLEX's four drives, 16 MB for each
const RK_FIRST = 458752, RK_SECTORS = 4872;     // and from 224 MB on the PDP-11's four, 4 MB apart
const OS8_FIRST = 491520, OS8_SECTORS = 6496;   // and from 240 MB on the PDP-8's two
const ELF_FIRST = 786432, ELF_SECTORS = 65536;  // and from 384 MB on Elf/OS's disk, for the 1802

if (typeof module !== 'undefined') module.exports = { Machine, Second, Card, Panel, FlexDisk, FAULTS, CLOCK, BANK, BANKS, ALL, CPM_FIRST, DRIVE_SECTORS, UNITS, VOL_SECTORS, FLEX_FIRST, FLEX_SECTORS, RK_FIRST, RK_SECTORS, OS8_FIRST, OS8_SECTORS, ELF_FIRST, ELF_SECTORS, inflate };
