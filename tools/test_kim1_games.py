#!/usr/bin/env python3
"""Play the games of The First Book of KIM on the KIM-1 in ROM bank 12, as docs/kim1.md says: each is loaded from the card with $1873,
started with GO, and played with keys, by a script that looks at the digits.

    python3 tools/test_kim1_games.py            all of them, with a panel and with the terminal as one
    python3 tools/test_kim1_games.py NAME ...   some: lander, wumpus, asteroid ... and lander_t, wumpus_t with the terminal
"""
import os
import re
import sys
from concurrent.futures import ThreadPoolExecutor, as_completed

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_kim1                                       # noqa: E402
import kim1                                             # noqa: E402
from kim1 import Kim, Wrong, check                      # noqa: E402

CARD = os.path.join(kim1.B, 'games{}.img')


def start(panel, number, at, name):
    """Load a game from the card and start it, as the manual says."""
    card = CARD.format(name + str(int(panel)))
    open(card, 'wb').write(build_kim1.new_card().image())
    k = Kim(panel=panel, card=card)
    k.show(0xF1)
    k.press('DA', '00')
    k.show(0x17F9)
    k.press('DA', f'{number:02X}')
    k.go(0x1873)
    check(k.until(lambda: k.text()[:4] == '0000', 5000), f'it was not loaded: {k.text()}')
    k.show(at)
    return k


def stop(k):
    """Every game must stop at ST, and the monitor must be there again."""
    k.press('ST')
    k.show(0x1C00)
    check(k.text()[:7] == '1C00 85', f'after ST: {k.text()}')
    k.close()


def lander(panel):
    """Down to the ground, by looking at the height and the speed only."""
    k = start(panel, 1, 0x200, 'lander')
    k.press('GO')
    k.run(100)
    check(k.text()[:2] == '44' or k.text()[:4] == '4500', f'it starts at {k.text()}')
    k.press('F')
    k.run(200)
    check(k.text()[0] == 'F', f'the fuel: {k.text()}')
    k.press('A')
    k.run(200)
    thrust, height, speed, seconds = None, 4500, 0, 0
    while True:
        t = k.text()
        if t[:4] in ('5AFE', 'dEAd'): break             # what it says on the ground
        while not (t[:4] + t[5:7]).isdigit():           # (the terminal draws a digit in three lines: this was in between)
            k.run(5)
            t = k.text()
            check(seconds < 200, f'no number: {t}')
            seconds += 0.005
        height, speed = int(t[:4]), int(t[5:7])
        want = min(85, max(3, (5 * height) ** 0.5))     # as fast as can still be slowed down from
        push = '9' if speed > want + 1 else '1' if speed < want - 5 else '5'
        if push != thrust: k.press(push)
        thrust = push
        k.run(100)
        seconds += 0.1
        check(seconds < 200, f'it never lands: {t}')
    check(t[:4] == '5AFE' and int(t[5:7]) <= 5, f'it came down badly: {t}')
    stop(k)
    return f'SAFE at {int(t[5:7])} feet a second, after {seconds:.0f} seconds and more'


def wumpus(panel):
    """Walk to a room beside Wumpus and throw the gas. Where he is, is read from memory: that part is not fair."""
    k = start(panel, 2, 0x305, 'wumpus')
    k.poke(0x229, [1])                                  # the letters ten times as fast: the manual says how
    k.press('GO')
    k.run(100)
    now = lambda n, at: list(k.peek(at, n))
    seen, walked = [], 0

    def ready(ms=60000):
        """Wait until the program waits for a key: the digits stay as they are."""
        last, same = None, 0
        for _ in range(ms // 50):
            k.run(50)
            s = k.segments()[:6]
            for _ in range(5):                          # the terminal draws a digit in three lines, and a new picture takes it up to
                k.run(10)                               #   8 ms: so look when it stands still. A picture is there for 76 ms
                was, s = s, k.segments()[:6]
                if s == was: break
            if s != last:
                same = 0
                seen.append(''.join(kim1.SEGMENTS.get(b, '?') for b in s))
            else: same += 1
            last = s
            if same == 8: return
        raise Wrong('it never asks for a room')
    ready()
    text = ''.join(s[-1] for s in seen).replace(' ', '')
    # (it runs past, and a look every 60 ms can see a letter twice: so two that are the same count as one)
    check(re.search(r'A.*rE.*in.*-tUnEL5LEAd', re.sub(r'(.)\1+', r'\1', text)), f'what it says: {text}')
    while True:
        you, him, *bad = now(6, 0xCA)
        around = now(4, 0xC6)
        table = lambda room: [k.peek(0x50 + 16 * i + room)[0] for i in range(4)]
        check(around == table(you), 'the rooms around')
        if him in around: break
        gone = {you: None}                              # the way there: not through a pit or bats
        todo = [you]
        while todo:
            room = todo.pop(0)
            for n in table(room):
                if n not in gone and n not in bad:
                    gone[n] = room
                    todo.append(n)
        check(him in gone, 'there is no way to him')
        way = him
        while gone[way] != you: way = gone[way]
        k.press(f'{way:X}')
        ready()
        walked += 1
        check(k.peek(0xCA)[0] == way, 'he did not go there')
    k.press('PC')
    ready()
    del seen[:]
    k.press(f'{him:X}')
    k.run(4000)
    for _ in range(100):
        k.run(50)
        seen.append(''.join(kim1.SEGMENTS.get(b, '?') for b in k.segments()[:6]))
    check(any('GrEAt' in s or 'GrEA' in s for s in seen), f'he was not caught: {seen}')
    stop(k)
    return f'{walked} rooms, and Wumpus gives a hug'


def asteroid(panel):
    k = start(panel, 3, 0x200, 'asteroid')
    k.press('GO')
    where = lambda: k.peek(0xE7)[0]                     # the bit of the digit that the ship is in
    k.run(100)
    one = where()
    k.press('0', ms=150)                                # (it looks at the keys about 10 times a second)
    check(where() != one or one == 0x20, 'it does not go left')
    ship = set()
    for _ in range(40):
        ship |= {i for i, b in enumerate(k.segments()[:6]) if b & 8}
        k.run(20)
    check(ship, 'there is no ship')
    k.press('3', '3', ms=150)
    check(k.until(lambda: k.text()[:3] == '000' and k.text()[5:7].strip(), 60000), f'it is never hit: {k.text()}')
    k.run(300)
    t = k.text()
    k.run(500)
    check(k.text() == t, 'the number does not stay')
    stop(k)
    return f'hit, and the number is {t[:4]}{t[5:7]}'


def farmer(panel):
    k = start(panel, 4, 0x200, 'farmer')
    k.press('GO')
    got, corn = k.peek(0x6D)[0], k.peek(0x6E)[0]
    whole = lambda: any(k.peek(0x60, 6)) and not any(k.peek(0x66, 6)) and k.peek(0x6C) == b'\xFF'
    for n in range(3):
        check(k.until(whole, 20000), 'no animal comes')
        k.press(f'{k.peek(0x6F)[0]:X}')
        check(k.peek(0x6C) == b'\0', 'it does not turn round')
        check(k.until(lambda: k.peek(0x6D)[0] == got + n + 1, 20000), 'it is not counted')
    check(k.until(lambda: k.peek(0x6E)[0] == corn - 1, 20000), 'an animal that nobody calls takes no corn')
    k.poke(0x6E, [1])
    check(k.until(lambda: k.text()[:4] == '0000', 20000), 'the corn is gone, and it does not end')
    k.close()
    return 'three shooed, one ate corn, and the end'


def blackjack(panel):
    k = start(panel, 5, 0x200, 'blackjack')
    k.press('GO')
    check(k.until(lambda: k.text()[:4] == 'bEt?', 20000), f'no bet: {k.text()}')
    money, hands = 20, []
    check(k.text()[5:7] == '20', f'the money: {k.text()}')
    for _ in range(4):
        k.press('5')
        k.run(300)
        cards = k.text()
        check(cards[0] not in ' b' and cards[1] != ' ', f'the cards: {cards}')
        k.run(1500)                                     # (it lets you look at them for a second, and sees no key)
        k.press('0')
        check(k.until(lambda: k.text()[:3] == 'tot', 5000), f'no total: {k.text()}')
        check(k.until(lambda: k.text()[:4] == 'bEt?', 30000), f'no new bet: {k.text()}')
        now = int(k.text()[5:7])
        check(now - money in (-5, 0, 5), f'{money} became {now}')
        hands.append(now - money)
        money = now
        if money < 5: break
    stop(k)
    return f'{len(hands)} hands: {" ".join(f"{h:+}" for h in hands)}'


def bagels(panel):
    k = start(panel, 6, 0x200, 'bagels')
    k.press('GO')
    k.run(700)
    secret = ''.join(f'{b:X}' for b in k.peek(0, 4))
    check(all('A' <= c <= 'F' for c in secret), secret)
    wrong = ''.join('ABCDEF'['ABCDEF'.index(c) - 1] for c in secret[:1]) + secret[1:]
    k.press(wrong)
    check(k.until(lambda: k.text()[5:7] == '30', 3000), f'{wrong} for {secret}: {k.text()}')
    check(k.text()[:4].upper() == wrong, k.text())
    k.run(8000)
    k.press('GO')
    k.press(secret)
    check(k.until(lambda: k.text()[5:7] == '40', 3000), f'{secret} for {secret}: {k.text()}')
    stop(k)
    return f'{wrong} is 3 and 0, {secret} is 4 and 0'


def horses(panel):
    k = start(panel, 7, 0x200, 'horses')
    k.press('GO')
    speed = lambda: list(k.peek(0x8C, 3))
    laps = {k.peek(0x8F)[0]}
    for n in range(4000):
        if n % 6 == 0 and n < 60: k.press('C')
        k.run(40)
        laps.add(k.peek(0x8F)[0])
        if k.peek(0x8F)[0] & 0x80 and k.segments()[5] & 6 == 6: break
    else: raise Wrong('nobody wins')
    check(len(laps) >= 8, f'laps: {laps}')
    k.run(500)
    row = k.segments()[:6]
    k.run(500)
    check(row == k.segments()[:6], 'the end does not stay')
    first = [name for bit, name in ((1, 'Prince Charming'), (0x40, 'Colorado Cowboy'), (8, 'Irish Rair')) if row[5] & bit]
    check(first, f'nobody is at the line: {row}')
    stop(k)
    return f'eight laps, and {" and ".join(first)} won'


def bandit(panel):
    k = start(panel, 8, 0x200, 'bandit')
    k.press('GO')
    k.run(200)
    check(k.text()[5:7] == '25', f'the money: {k.text()}')
    money, spins = 25, []
    for _ in range(4):
        k.press('1')
        check(k.until(lambda: k.text()[5:7].isdigit() and int(k.text()[5:7]) == money - 1, 1000), f'a dollar: {k.text()}')
        last = None
        while last != (last := k.segments()): k.run(2500)       # until everything stands still
        now = int(k.text()[5:7])
        check(now - money + 1 in (0, 2, 5, 10, 15), f'{money} became {now}: {k.text()}')
        spins.append(now - money + 1)
        money = now
    stop(k)
    return f'{len(spins)} spins paid {spins}'


TESTS = {}
for f in lander, wumpus, asteroid, farmer, blackjack, bagels, horses, bandit:
    TESTS[f.__name__] = lambda f=f: f(True)
    TESTS[f.__name__ + '_t'] = lambda f=f: f(False)


def main():
    kim1.setup()
    names = sys.argv[1:] or list(TESTS)

    def one(name):
        try:
            return name, True, TESTS[name]()
        except Wrong as e:
            return name, False, str(e)
        except Exception as e:
            return name, False, repr(e)
    bad = 0
    with ThreadPoolExecutor(os.cpu_count()) as pool:
        for name, ok, what in (f.result() for f in as_completed([pool.submit(one, n) for n in names])):
            print(f'{name:<12}{"ok   " if ok else "WRONG"}  {what}', flush=True)
            bad += not ok
    print(f'{len(names) - bad} of {len(names)} passed')
    return bad


if __name__ == '__main__':
    sys.exit(main())
