"""A small fitter for the ATF1504AS-10 in a PLCC-44, for the two chips of this folder. Microchip has one of its own, for Windows only.

It needs a clone of github.com/whitequark/prjbureau, where every fuse and switch of the chip is written down (licence: 0BSD), and bitarray from pip.

A design is a list of cells. A cell has up to five products, and each product has a place with a meaning:

    1, 3, 4, 5   go to the cell's OR. Instead, 3 can clear the register, 4 can be its enable, and 5 can turn the pin on
    2            is XORed with the OR, or goes straight to the register

A product is {signal: 1 or 0, ...}: all of them have to be so. Design.fit() finds a place for everything, Design.fuses() writes the .jed, and Chip
reads a .jed back and does what a chip with those fuses would do. That can be a .jed of Microchip's fitter too:  mmu.py PRJBUREAU --jed FILE
"""
import json, os, random, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))


def bureau(path):
    """The chip's map. One gap in it is filled: four options of cell 46. The five fuses that nobody claims there are where cell 62 has them, 80 further on, as with all the others."""
    global X, MC, SW, BL, GL, CF, PIN, read_jed, write_jed, bitarray
    sys.path.insert(0, path)
    from bitarray import bitarray
    from util.fuseconv import read_jed, write_jed
    X = json.load(open(path + '/database.json'))['ATF1504AS']
    MC, SW, BL, GL, CF, PIN = X['macrocells'], X['switches'], X['blocks'], X['globals'], X['config'], X['pins']['PLCC44']
    for o in ('oe_mux', 'd_mux', 'dfast_mux', 'o_mux'):
        MC['MC46'].setdefault(o, dict(fuses=[n + 80 for n in MC['MC62'][o]['fuses']], values=MC['MC62'][o]['values']))


JTAG = {'M8': 'TDI', 'M32': 'TMS', 'M48': 'TCK', 'M56': 'TDO'}
POWER = {**{n: 'GND' for n in (10, 22, 30, 42)}, **{n: 'VCC' for n in (3, 15, 23, 35)}}
NORMAL = dict(pt_power='on', pt1_mux='sum', pt2_mux='xor', pt3_mux='sum', pt4_mux='sum', pt5_mux='sum', pt4_func='ce', pt5_func='as', gclk_mux='GCLK1', gclr_mux='GND', xor_a_mux='sum',
              xor_b_mux='VCC_pt12', storage='dff', low_power='off', output_driver='push_pull', slew_rate='fast', oe_mux='GND')


class Design:
    def __init__(self, name, inputs, clocks, reset=None, groups=()):
        """clocks: {'C1' or 'C2': signal}, for the two clock pins: the chip's first and second clock. reset: the signal on the clear pin."""
        self.name, self.inputs, self.clocks, self.reset, self.groups = name, inputs, clocks, reset, groups
        self.cells, self.notes = {}, []

    def register(self, name, d, clock=0, enable=None, clear=False, clear_when=None, pin=False, on=None, xor=None, slow=False):
        """d: one product, or up to three for the OR. xor: one more, which is XORed with them."""
        o = dict(NORMAL, gclk_mux=f'GCLK{clock + 1}', fb_mux='sync'); p = [None] * 5
        d = d if isinstance(d, list) else [d]
        if len(d) == 1 and not pin and not xor:                 # straight to the register, by product 2. Then products 1, 3 and 5 are free, for a neighbour
            o.update(d_mux='fast', dfast_mux='pt2', reset='GND'); p[1] = d[0]
        else:
            o.update(d_mux='comb', dfast_mux='pad', xor_invert='off'); p[1] = xor
            for place, t in zip([i for i, used in ((0, 0), (2, clear_when), (4, on)) if not used], d, strict=False): p[place] = t
            assert sum(t is not None for t in p) - (xor is not None) == len(d), ('too many products', name)
        if enable: p[3] = enable; o['pt4_mux'] = 'clk_ce'
        if clear_when: p[2] = clear_when; o['pt3_mux'] = 'ar'
        if clear: o['gclr_mux'] = 'GCLR'
        self._pin(o, p, pin, on, slow); self.cells[name] = dict(p=p, o=o, pin=pin, wide=None, reg=True, d=d, xor=xor, low=False)

    def output(self, name, terms, pin=True, on=None, low=False, xor=None, slow=False):
        """Logic without a register. low: the pin (or the signal) is the other way up. xor: one more product, XORed with the rest."""
        # The cell's last gate is OR ^ product 2. With pt2_mux on 'sum' it is OR ^ 1, which turns the signal over (product 2 is not used then)
        o = dict(NORMAL, d_mux='comb', dfast_mux='pt2', fb_mux='comb', xor_invert='off', pt2_mux='sum' if low else 'xor'); p = [None] * 5; wide = None
        assert not (low and xor); p[1] = xor
        room = [0, 2, 3] if on else [0, 2, 3, 4]
        if len(terms) > len(room): wide = terms
        else:
            for place, t in zip(room, terms): p[place] = t
        self._pin(o, p, pin, on, slow); self.cells[name] = dict(p=p, o=o, pin=pin, wide=wide, reg=False, d=terms, xor=xor, low=low)

    def _pin(self, o, p, pin, on, slow):
        if slow: o['slew_rate'] = 'slow'
        if on: assert p[4] is None; p[4] = on; o.update(pt5_mux='as_oe', pt5_func='oe', oe_mux='VCC_pt5')
        elif pin: o['oe_mux'] = 'VCC_pt5'

    # ---- where everything goes
    def problem(self):
        """The text that place.cpp reads."""
        sig = {**{f'MC{i}_FB': i - 1 for i in range(1, 65)}, **{f'M{i}_PAD': 63 + i for i in range(1, 65)}, 'R_PAD': 128, 'C1_PAD': 129, 'C2_PAD': 130, 'E1_PAD': 131}
        out = []
        for b in 'ABCD':
            for u in BL[b]['switches']:
                v = [sig[k] for k in SW[u]['mux']['values'] if k in sig]; out.append(' '.join(map(str, [len(v)] + v)))
        free = lambda i: 0 if f'M{i}' in JTAG else int(PIN.get(f'M{i}', 0))
        out.append(' '.join(map(str, [free(i) for i in range(1, 65)] + [0 if 'C2' in self.clocks else int(PIN['C2']), int(PIN['E1'])])))
        number = {c: i for i, c in enumerate(self.cells)}
        def signal(s):
            if s in number: return number[s]
            if s in self.inputs: return 64 + self.inputs.index(s)
            if s in self.both: return 128 + number[self.both[s]]
            if s in self.clocks.values(): return 192 + list(self.clocks.values()).index(s)
        for c in list(self.cells.values()) + [None] * (64 - len(self.cells)):
            if c is None: out.append('0 1 0 0'); continue
            terms = [t for t in c['p'] + (c['wide'] or []) if t]
            n = [signal(s) for s in sorted({s for t in terms for s in t})]; assert None not in n, terms
            lend = c['reg'] and c['o']['d_mux'] == 'fast' and not c['pin']
            own = 3 if c['o']['pt5_mux'] == 'as_oe' else 4
            borrow = 0 if not c['wide'] else -(-(len(c['wide']) - own) // 3)
            out.append(' '.join(map(str, [int(c['pin']), int(lend), borrow, len(n)] + n)))
        groups = [[signal(s) if signal(s) < 128 else signal(s) - 128 for s in g] for g in self.groups]
        return '\n'.join(out + [f'{len(self.inputs)} {len(groups)}'] + [' '.join(map(str, [len(g)] + g)) for g in groups]) + '\n'

    both = {}                                                   # {'D0': cell}: an input that shares its pin with an output

    def fit(self, seeds=(1, 2), seconds=60, weight=0.15):
        with tempfile.TemporaryDirectory() as tmp:
            subprocess.run(['g++', '-O3', '-o', tmp + '/place', HERE + '/place.cpp'], check=True)
            open(tmp + '/p', 'w').write(self.problem())
            runs = [subprocess.Popen([tmp + '/place', tmp + '/p', str(s), str(seconds), str(weight)], stdout=subprocess.PIPE, text=True) for s in seeds]
            found = [r.communicate()[0] for r in runs]
        score = lambda t: (float(t.split()[1]) + float(t.split()[5]), float(t.split()[12]))
        best = min(found, key=score); assert score(best)[0] == 0, best
        open(f'{HERE}/{self.name}.place', 'w').write(best)

    def load(self):
        rows = [[int(v) for v in l.split()] for l in open(f'{HERE}/{self.name}.place') if l[0] != '#']
        names = list(self.cells); self.at = {names[f]: f'MC{m + 1}' for m, f in enumerate(rows[0]) if f < len(names)}
        self.pad = {n: f'M{p + 1}' if p < 64 else ('C2', 'E1')[p - 64] for n, p in zip(self.inputs, rows[1] if len(rows) > 1 else [])}
        self.pad.update({s: c for c, s in self.clocks.items()})
        if self.reset: self.pad[self.reset] = 'R'
        for s, c in self.both.items(): self.pad[s] = 'M' + self.at[c][2:]
        self.pins = {**POWER, **{int(PIN[p]): n for p, n in JTAG.items()}, **{int(PIN[p]): n for n, p in self.pad.items()}}
        for n, c in self.cells.items():
            if c['pin'] and n not in self.both.values(): self.pins[int(PIN['M' + self.at[n][2:]])] = n
        for n in range(1, 45): self.pins.setdefault(n, 'spare')

    # ---- the fuses
    def fuses(self, comment):
        self.load(); T = {m: [None] * 5 for m in MC}; O = {m: dict(NORMAL, d_mux='fast', dfast_mux='pt2', fb_mux='sync', reset='GND') for m in MC}
        line = lambda s: self.at[s] + '_FB' if s in self.cells else self.pad[s] + '_PAD'
        for n, c in self.cells.items():
            m = self.at[n]; T[m] = [t and {line(s): v for s, v in t.items()} for t in c['p']]; O[m] = dict(c['o'])
        for n, c in self.cells.items():
            if not c['wide']: continue
            m = int(self.at[n][2:]); room = [(f'MC{m}', i) for i in (0, 2, 3, 4)]; q = m
            while len(room) < len(c['wide']):                    # products borrowed from the cells just before it
                q -= 1; assert (q - 1) // 8 == (m - 1) // 8 and O[f'MC{q}']['d_mux'] == 'fast'
                O[f'MC{q}'].update(xor_a_mux='VCC_pt2'); room += [(f'MC{q}', i) for i in (0, 2, 4)]
            for (k, i), t in zip(room, c['wide']): assert T[k][i] is None; T[k][i] = {line(s): v for s, v in t.items()}
        route, self.used = {}, {}
        for b, block in BL.items():
            want = sorted({s for m in block['macrocells'] for t in T[m] if t for s in t}); owner = {}
            def way(s, seen):
                for u in block['switches']:
                    if s in SW[u]['mux']['values'] and u not in seen:
                        seen.add(u)
                        if u not in owner or way(owner[u], seen): owner[u] = s; return True
                return False
            for s in want: assert way(s, set()), ('no way in for', s, b)
            route[b] = {s: u for u, s in owner.items()}; self.used[b] = len(want)
        fuse = bitarray(34192); fuse.setall(1); fuse[0:30720] = 0
        def put(field, key):
            for i, n in enumerate(field['fuses']): fuse[n] = field['values'][key] >> i & 1
        for m, cfg in MC.items():
            for i, t in enumerate(T[m]):
                a, z = cfg['pterm_ranges'][f'PT{i + 1}']
                if t:
                    fuse[a:z] = 1
                    for s, v in t.items(): fuse[a + BL[cfg['block']]['pterm_points'][route[cfg['block']][s] + ('_P' if v else '_N')]] = 0
            for o, v in O[m].items(): put(cfg[o], v)
        for b in BL:
            used = {u: s for s, u in route[b].items()}
            for u in BL[b]['switches']: put(SW[u]['mux'], used.get(u, 'GND1'))
        for i, c in enumerate(('C1', 'C2')): put(GL[f'GCLK{i + 1}']['mux'], c + '_PAD'); put(GL[f'GCLK{i + 1}']['invert'], 'off')
        put(GL['GCLR']['invert'], 'off')
        for n in range(1, 7): put(GL[f'GOE{n}']['mux'], 'GND1')
        for k, v in dict(termination='bus_keeper', pd1_pin_func='user', pd2_pin_func='user', reset_hysteresis='small', jtag_pin_func='jtag', arming_switch='safe', read_protection='off').items(): put(CF[k], v)
        for p, v in CF['pins'].items():
            for o in v: put(v[o], 'pull_up' if o == 'termination' else 'off')
        with open(f'{HERE}/{self.name}.jed', 'w') as f: write_jed(f, fuse, comment=comment)
        with open(f'{HERE}/{self.name}.pins', 'w') as f:
            for n in range(1, 45): f.write(f'{n:2} {self.pins[n]}\n')

    # ---- the same for WinCUPL, and Microchip's own fitter
    def cupl(self, title):
        s_ = lambda s: s.strip('/').replace('.', '') + ('N' if s[0] == '/' else '')
        both = {c: s for s, c in self.both.items()}         # an output that shares its pin has the pin's name
        mine = lambda n: both.get(n, s_(n))
        term = lambda t: ' & '.join(('' if v else '!') + mine(s) for s, v in t.items())
        o = [f'Name {self.name.upper()} ;', 'PartNo VMH11 ;', 'Date 01/01/2027 ;', 'Revision 01 ;', 'Designer Robb Bates ;', 'Company B8S ;', 'Assembly VMH11 ;', 'Location U ;', 'Device f1504ispplcc44 ;', '',
             f'/* {title} Written by {self.name}.py, which says more, as does {self.name}.v. */', 'PROPERTY ATMEL { preassign keep } ;', '']
        o += [f'PIN {n:2} = {mine(s)} ;' for n, s in sorted(self.pins.items()) if s not in ('GND', 'VCC', 'TDI', 'TDO', 'TMS', 'TCK', 'spare')] + ['']
        o += [f'PINNODE = {s_(n)} ;' for n, c in self.cells.items() if not c['pin']] + ['']
        ck = list(self.clocks.values())
        for n, c in self.cells.items():
            w = mine(n); body = '\n     # '.join(term(t) for t in c['d']) or "'b'0"
            if c['xor']: body = f'({body}) $ ({term(c["xor"])})'
            o.append(f"{'!' if c['low'] else ''}{w}{'.D' if c['reg'] else ''} = {body} ;")
            if c['reg']:
                o.append(f"{w}.CK = {s_(ck[int(c['o']['gclk_mux'][-1]) - 1])} ;")
                if c['o']['pt4_mux'] == 'clk_ce': o.append(f"{w}.CE = {term(c['p'][3])} ;")
                if c['o']['gclr_mux'] == 'GCLR': o.append(f'{w}.AR = {s_(self.reset)} ;')
                if c['o']['pt3_mux'] == 'ar': o.append(f"{w}.AR = {term(c['p'][2])} ;")
            if c['o']['pt5_mux'] == 'as_oe': o.append(f"{w}.OE = {term(c['p'][4])} ;")
        open(f'{HERE}/{self.name.upper()}.PLD', 'w', newline='').write('\r\n'.join('\n'.join(o).split('\n')) + '\r\n')


def given():
    """The file behind --jed: then that is what gets tried, and nothing is written."""
    return sys.argv[sys.argv.index('--jed') + 1] if '--jed' in sys.argv else None


class Chip:
    """What a chip with the fuses of a .jed does, whoever made it. Everything comes from the fuses but the names of the pins."""
    def __init__(self, design, jed=None):
        self.d = design; F = bitarray(read_jed(open(jed or f'{HERE}/{design.name}.jed'))[0])
        def get(field):
            v = sum(F[n] << i for i, n in enumerate(field['fuses'])); return next(k for k, w in field['values'].items() if w == v)
        sw = {u: get(s['mux']) for u, s in SW.items()}; self.cells = []
        self.clock_pin = {g: get(GL[g]['mux']) for g in ('GCLK1', 'GCLK2', 'GCLK3')}
        self.enable_line = {f'GOE{n}': (get(GL[f'GOE{n}']['mux']), get(GL[f'GOE{n}']['invert']) == 'on') for n in range(1, 7)}
        for m, cfg in MC.items():
            pts = []; points = BL[cfg['block']]['pterm_points']
            for i in range(5):
                a, z = cfg['pterm_ranges'][f'PT{i + 1}']; r = F[a:z]
                if not r.count(1): pts.append(None); continue
                left, t = r.count(0), []
                for net, n in points.items():
                    if r[n]: continue
                    left -= 1
                    if net.endswith('_FLB'): t.append((net, 1))             # the foldback of a cell of this block
                    else: u, pol = net.rsplit('_', 1); t.append((sw[u], int(pol == 'P')))
                assert not left; pts.append(t)
            o = {k: get(v) for k, v in cfg.items() if isinstance(v, dict) and 'fuses' in v}
            unused = o['fb_mux'] == o['o_mux'] == 'comb' and o['xor_b_mux'] == 'VCC_pt12'       # nobody looks at this cell's register
            assert unused or o['storage'] == 'dff' and (o['pt4_mux'], o['pt4_func']) != ('clk_ce', 'clk'), ('a latch, or a clock of its own: this reader does not know that', m, o)
            assert o['output_driver'] == 'push_pull', m
            if o['gclk_mux'] in self.clock_pin: assert get(GL[o['gclk_mux']]['invert']) == 'off'
            if o['gclr_mux'] == 'GCLR': assert get(GL['GCLR']['invert']) == 'off'
            self.cells.append((m, pts, o))
        self.q = {m: random.getrandbits(1) for m in MC}
        self.v = {**{p + '_PAD': 0 for p in [f'M{i}' for i in range(1, 65)] + ['C1', 'C2', 'E1', 'R']}, **{m + k: 0 for m in MC for k in ('_FB', '_FLB')}, 'GND1': 0, 'GND0': 0}

    def set(self, signals):
        for s, x in signals.items(): self.v[self.d.pad[s] + '_PAD'] = x

    def settle(self, rounds=16):
        """The pins that are on, {name of the signal: 0 or 1}, after everything has come to rest. The names are those of Project Bureau's tables."""
        v, q = self.v, self.q
        for _ in range(rounds):
            before = [v[m + k] for m in MC for k in ('_FB', '_FLB')]; cas = 0; self.ctl = {}; out = {}
            for m, pts, o in self.cells:
                p = [0 if t is None else int(all(v[n] == w for n, w in t)) for t in pts]
                st = cas | (p[0] & (o['pt1_mux'] == 'sum')) | (p[1] & (o['pt2_mux'] == 'sum')) | (p[2] & (o['pt3_mux'] == 'sum')) | (p[3] & (o['pt4_mux'] == 'sum')) | (p[4] & (o['pt5_mux'] == 'sum'))
                y1 = p[0] if o['pt1_mux'] == 'flb' else 1; y2 = p[1] if o['pt2_mux'] == 'xor' else 1; summed = o['xor_a_mux'] == 'sum'
                clear = o['pt3_mux'] == 'ar' and p[2] or o['gclr_mux'] == 'GCLR' and v['R_PAD']
                if clear: q[m] = 0
                elif o['pt5_mux'] == 'as_oe' and o['pt5_func'] == 'as' and p[4]: q[m] = 1
                plain = o['xor_b_mux'] == 'VCC_pt12'
                # As measured on a chip: the table at the end of Project Bureau's notes/xor.txt. (Its docs/options leave out the inverter at the end, which xor_invert is)
                turn = o['xor_invert'] == 'on'
                xt = (st if summed else y2) ^ (1 - q[m] if not plain else 1 if turn else y2 if summed else y1) ^ turn; cas = 0 if summed else st
                v[m + '_FLB'] = 1 if plain and not summed and o['xor_invert'] == 'off' or o['pt1_mux'] != 'flb' else 1 - p[0]
                d = xt if o['d_mux'] == 'comb' else p[1] if o['o_mux'] == 'comb' else v['M' + m[2:] + '_PAD']
                self.ctl[m] = (d, 0 if clear else p[3] if o['pt4_mux'] == 'clk_ce' else 1, self.clock_pin.get(o['gclk_mux']))
                v[m + '_FB'] = xt if o['fb_mux'] == 'comb' else q[m]
                oe = o['oe_mux']; line, turned = self.enable_line.get(oe, (None, False))
                if (p[4] if o['pt5_mux'] == 'as_oe' and o['pt5_func'] == 'oe' else 1) if oe == 'VCC_pt5' else oe != 'GND' and v[line] != turned: out['M' + m[2:]] = xt if o['o_mux'] == 'comb' else q[m]
            if before == [v[m + k] for m in MC for k in ('_FB', '_FLB')]: break
        else: raise SystemExit('it does not come to rest')
        return {self.d.pins.get(int(PIN[m]) if m in PIN else 0, m): x for m, x in out.items()}

    def rise(self, clock):
        """One of the clock pins goes up: 'C1' or 'C2'."""
        self.settle()
        for m, (d, enable, c) in self.ctl.items():
            if enable and c == clock + '_PAD': self.q[m] = d


def against(name, log):
    """Gives NAME.v the same as the chip got, and compares. NAME_test.v reads the lines of the log."""
    with tempfile.TemporaryDirectory() as tmp:
        open(tmp + '/log', 'w').write('\n'.join(log) + '\n')
        subprocess.run(['iverilog', '-g2012', '-o', tmp + '/t', f'{HERE}/{name}_test.v', f'{HERE}/{name}.v'], check=True)
        told = subprocess.run([tmp + '/t', f'+log={tmp}/log'], check=True, capture_output=True, text=True).stdout.split('\n')
    print(f'the fuses against {name}.v:', told[0])
    if ', 0 wrong' not in told[0]: print('\n'.join(told[1:12])); raise SystemExit(1)
