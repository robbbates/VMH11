#!/usr/bin/env python3
"""Pack bytes so that they take less of a ROM, for SQUEEZE in tools/asm.py. (By itself it does nothing but try that out: python3 tools/squeeze.py FILE)

Two ideas do the work.

1. Bytes repeat what came a little earlier: in a text the endings of words, in a program the same few instructions. So the packed form says one of two things, over
   and over: "here is a new byte", or "copy so many bytes from so far back".

2. All of that is said in yes and no, and most of those answers can be guessed. A bit that is nearly always 1 should not cost a whole bit. So for each QUESTION there
   is a cell with the chance, out of 256, that its answer is 1. The likelier an answer was, the less it costs: a half costs 1 bit, 15/16 costs a tenth of one. After each
   answer the chance moves a 16th of the way towards it. The unpacker moves its cells in the same way, so nothing has to be said about them.

Shrinkler, by Aske Simon Christensen, and upkr, by Dennis Ranke, pack programs of 4K in this way. The form here is close to upkr's, and the code is ours.

THE QUESTIONS. Two pages of cells, all $80 at the start: a half.
        a part begins with where it goes: two NEW BYTES, low half first. A high half of 255: that was all. Then, again and again:
        page 0, cell 1 or 2     is it a copy? (Cell 2 right after a copy)
        NEW BYTE                8 bits, the top one first. The cell in page 1 is a 1 and the bits that there were: so each bit's guess knows the ones before it
        COPY                    page 0, cell 3: from a new distance? (Not asked right after a copy: it has to be new)
          the distance          a NUMBER, from cell $40 on. 1 means: this part is finished. Else 2 less than that is how many times 64 the distance less 1 has,
                                and what is over comes as 6 plain bits, the top one first. (They are as good as random, and a plain bit is ten times as quick)
          how many              a NUMBER, from cell $80 on
        NUMBER                  1 at first. "Is there another bit?" and that bit, until there is none. Each question has the next cell

HOW AN ANSWER COSTS LESS THAN A BIT ("asymmetric numeral systems", Jarek Duda 2009). The unpacker has one number X of 16 bits, with its top bit on. Its low byte decides:
it is below the chance p for a 1, or not for a 0. As all low bytes come equally often, that is right as often as it should be. What X still knows is put together
again: X = p * (its high half) + the low half, or (256 - p) * (high half) + (low half - p) for a 0. That is smaller than X was, just by what the answer
was worth, and packed bits are shifted in at the bottom until the top bit is on again. The packer does all this backwards, from the last answer to the first.
"""
import functools
import math
import sys

COPY, AGAIN, FAR, LONG, BYTE = 1, 3, 0x40, 0x80, 0x100  # the cells
PLAIN = 6                                               # how many bits of a distance are plain ones
LONGEST = 255


class Chances:
    """The cells. ask(cell, bit) notes one answer, and what the chance of a 1 was."""

    def __init__(self):
        self.cell = [128] * 512
        self.said = []                                  # (cell, bit, chance)

    def ask(self, cell, bit):
        p = self.cell[cell]
        self.said.append((cell, bit, p))
        less = 256 - p if bit else p                    # the chance of what did not happen
        less -= less >> 4
        self.cell[cell] = 256 - less if bit else less

    def far(self, d):
        self.number((d - 1 >> PLAIN) + 2, FAR)
        self.said += [(None, d - 1 >> i & 1, None) for i in range(PLAIN - 1, -1, -1)]

    def byte(self, b):
        for cell, bit in byte_asks(b):
            self.ask(cell, bit)

    def number(self, n, first):
        for cell, bit in number_asks(n, first):
            self.ask(cell, bit)


def byte_asks(b):
    return [(BYTE + ((b | 256) >> i + 1), b >> i & 1) for i in range(7, -1, -1)]


def number_asks(n, first):
    out = []
    for c in bin(n)[3:]:
        out += [(first, 1), (first + 1, int(c))]
        first += 2
    return out + [(first, 0)]


def costs(said):
    """What each answer costs, on average, in bits: from those that there were the last time."""
    count = [[1, 1] for _ in range(512)]
    for cell, bit, _ in said:
        if cell is not None:
            count[cell][bit] += 1
    return [[-math.log2(n / (a + b)) for n in (a, b)] for a, b in count]


def matches(data):
    """For each place, where the same bytes came before: [(how far back, how many)], the nearest first, and each farther one longer."""
    places, out = {}, []
    for i in range(len(data)):
        here, longest = [], 0
        for at in reversed(places.get(data[i:i + 1], ())):
            if longest and data[at + longest:at + longest + 1] != data[i + longest:i + longest + 1]:
                continue
            k = 0
            while k < LONGEST and i + k < len(data) and data[i + k] == data[at + k]:
                k += 1
            if k > longest:
                here.append((i - at, k))
                longest = k
        places.setdefault(data[i:i + 1], []).append(i)
        out.append(here)
    return out


def plan(data, found, cost):
    """The cheapest way to say data, by what the answers cost: [(how far back or 0 for a new byte, how many)].

    ways[i][copied] is the cheapest way found to say the first i bytes that ends with a copy or not: (bits, how far back the last copy went, the step, the way
    before it). Each i is done in turn, and offers a way to the places after it."""
    price = lambda asks: sum(cost[cell][bit] for cell, bit in asks)
    byte = [price(byte_asks(b)) for b in range(256)]
    long = [0] + [price(number_asks(n, LONG)) for n in range(1, LONGEST + 1)]
    far = functools.lru_cache(None)(lambda d: PLAIN + price(number_asks((d - 1 >> PLAIN) + 2, FAR)))
    never = (1e9, 0, None, None)
    ways = [[never, never] for _ in range(len(data) + 1)]
    ways[0][0] = (0, 0, None, None)

    def offer(i, copied, way):
        if way[0] < ways[i][copied][0]:
            ways[i][copied] = way
    for i in range(len(data)):
        for copied, here in enumerate(ways[i]):
            if here[2] is None and i:
                continue
            bits, last = here[:2]
            offer(i + 1, 0, (bits + cost[COPY + copied][0] + byte[data[i]], last, (0, 1), here))
            bits += cost[COPY + copied][1]
            if not copied and 0 < last <= i:
                k = 0
                while k < LONGEST and i + k < len(data) and data[i + k] == data[i + k - last]:
                    k += 1
                    offer(i + k, 1, (bits + cost[AGAIN][0] + long[k], last, (last, k), here))
            bits += 0 if copied else cost[AGAIN][1]
            shortest = 1
            for back, k in found[i]:
                there = bits + far(back)
                for n in range(shortest, k + 1):
                    offer(i + n, 1, (there + long[n], back, (back, n), here))
                shortest = k + 1
    way, steps = min(ways[-1]), []
    while way[2]:
        steps.append(way[2])
        way = way[3]
    return steps[::-1]


def say(parts, plans):
    """All the answers."""
    c = Chances()
    for (to, data), steps in zip(parts, plans):
        c.byte(to & 255)
        c.byte(to >> 8)
        at = last = copied = 0
        for back, n in steps:
            c.ask(COPY + copied, int(back > 0))
            if not back:
                c.byte(data[at])
            else:
                if not copied:
                    c.ask(AGAIN, int(back != last))
                if copied or back != last:
                    c.far(back)
                    last = back
                c.number(n, LONG)
            copied = int(back > 0)
            at += n
        c.ask(COPY + copied, 1)
        if not copied:
            c.ask(AGAIN, 1)
        c.number(1, FAR)
    c.byte(255)
    c.byte(255)
    return c.said


def stream(said):
    """The packed bytes for the answers: X and the bits after it. It is made from its end."""
    x, bits = 0x8000, []
    for cell, bit, p in reversed(said):
        if cell is None:
            bits.append(bit)
            continue
        f = p if bit else 256 - p
        while x >= f << 8:
            bits.append(x & 1)
            x >>= 1
        x = (x // f << 8) + x % f + (0 if bit else p)
    bits = bits[::-1]
    bits += [0] * (-len(bits) % 8)
    return bytes([x >> 8, x & 255]) + bytes(int(''.join(map(str, bits[i:i + 8])), 2) for i in range(0, len(bits), 8))


@functools.lru_cache(None)
def pack(parts):
    """The stream for some parts: ((where it goes, its bytes), ...). What the answers cost shows only when it is done: so it is planned a few times over,
    each time with the costs that came out the last time, and the best is kept."""
    assert all(data and to < 0xFF00 for to, data in parts)
    found = [matches(data) for _, data in parts]
    cost, best = costs([]), None
    for _ in range(6):
        said = say(parts, [plan(data, f, cost) for (_, data), f in zip(parts, found)])
        out = stream(said)
        if best is None or len(out) < len(best):
            best = out
        cost = costs(said)
    assert unpack(best) == parts
    return best


def unpack(packed):
    """What the program in the ROM does with it."""
    cell = [128] * 512
    x = packed[0] << 8 | packed[1]
    bits = iter([b >> i & 1 for b in packed[2:] for i in range(7, -1, -1)])

    def ask(c):
        nonlocal x
        p = cell[c]
        bit = x % 256 < p
        less = 256 - p if bit else p
        x = (256 - less) * (x >> 8) + x % 256 - (0 if bit else p)
        less -= less >> 4
        cell[c] = 256 - less if bit else less
        while x < 0x8000:
            x = x * 2 + next(bits, 0)
        return bit

    def byte():
        n = 1
        while n < 256:
            n = n * 2 + ask(BYTE + n)
        return n & 255

    def number(c):
        n = 1
        while ask(c):
            n = n * 2 + ask(c + 1)
            c += 2
        return n
    parts = []
    while True:
        to = byte() + 256 * byte()
        if to >= 0xFF00:
            return tuple(parts)
        out, back, copied = bytearray(), 0, 0
        while True:
            if not ask(COPY + copied):
                out.append(byte())
                copied = 0
                continue
            if copied or ask(AGAIN):
                back = number(FAR) - 2
                if back < 0:
                    break
                for _ in range(PLAIN):
                    back = back * 2 + next(bits)
                back += 1
            for _ in range(number(LONG)):
                out.append(out[-back])
            copied = 1
        parts.append((to, bytes(out)))


if __name__ == '__main__':
    raw = open(sys.argv[1], 'rb').read()
    print(f'{len(raw)} bytes come to {len(pack(((0x4000, raw),)))}')
