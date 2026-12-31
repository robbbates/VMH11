"""The menus that all our programs share, a second time, in Python: banks/shared/menu.asm is held against this.

A program's menus are a list of (name, [(letter, words, the key shown beside it, what it does)]). What it does is a name that the program's own test knows.
"""
SAYS = ' The letter of a menu, and then of a line. Or arrows, and Enter.  Esc: back'
BOX = 28


class Menus:
    def __init__(self, menus):
        self.menus = menus
        self.at, self.line = 0, 0                           # where they were last
        self.open = None                                    # or 'menu' or 'line': what a letter means

    def begin(self):
        self.open = 'menu'

    def key(self, k):
        """A key while they are open: a letter, or a key's name. What has to be done after it, or None. 'esc' if they only close."""
        if k in ('back', 'del', 'tab', 'nothing'):
            return None
        lines = self.menus[self.at][1]
        if k == 'enter':
            return self.do()
        if k in ('up', 'down'):
            self.line = max(0, min(len(lines) - 1, self.line + (1 if k == 'down' else -1)))
        elif k in ('left', 'right'):
            self.at, self.line = (self.at + (1 if k == 'right' else -1)) % len(self.menus), 0
        elif len(k) > 1 or isinstance(k, tuple):            # a key that is no letter does what it always does
            self.open = None
            return k
        else:
            k = k.upper() if k.isascii() else k
            names = [name[0] for name, _ in self.menus]
            letters = [line[0] for line in lines]
            if self.open == 'menu' and k in names:
                self.at, self.line = names.index(k), 0
            elif k in letters:
                self.line = letters.index(k)
                return self.do()
            else:
                return None
        self.open = 'line'
        return None

    def do(self):
        self.open = None
        return self.menus[self.at][1][self.line][3]

    def way(self, at, line, letters):
        """The keys from where they are now, not open yet, to that line, and Enter."""
        if letters:
            return ['esc', self.menus[at][0][0].lower(), self.menus[at][1][line][0].lower()]
        n = (at - self.at) % len(self.menus)
        return ['esc'] + (['right'] * n + ['down'] * line if n else ['down'] * (line - self.line) + ['up'] * (self.line - line)) + ['enter']

    def over(self, rows):
        """Rows of the screen, cells with a ~ before what is dark, and the menu over them. Where the cursor is, too."""
        names = [name for name, _ in self.menus]
        rows[0] = list((' ' + '   '.join(names)).ljust(80))
        at = sum(len(name) + 3 for name in names[:self.at])
        for c in range(at, at + len(names[self.at]) + 2):
            rows[0][c] = '~' + rows[0][c]
        for n, (letter, words, shown, _) in enumerate(self.menus[self.at][1]):
            box = list(f' {letter}  {words}'.ljust(BOX))
            assert len(box) == BOX and (not shown or box[-4:] == [' '] * 4), f'{words} is too long'
            if shown:
                box[-3:-1] = shown
            rows[n + 1][at:at + BOX] = box if n == self.line else ['~' + ch for ch in box]
        rows[23] = ['~' + ch for ch in SAYS.ljust(79)] + [' ']
        return rows, (self.line + 1, at + 1)
