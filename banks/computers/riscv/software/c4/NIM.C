// The last match. Each takes one, two or three, and who takes the last one has won.
// For C4, on VMH11 itself:    c4 nim
// C4 knows char, int, pointers, if, else, while, return and enum. So there is no "for" here, no array, and a variable gets its first number on a line of its own.
// The same file goes through rvcc.py on the PC too.
#include <stdio.h>
#include "vmh11.h"

int ask() {                             // a number from 1 to 3
  int key;
  printf("How many do you take? ");
  key = key_get();
  while (key < '1' || key > '3') key = key_get();
  printf("%c\n", key);
  return key - '0';
}

void show(int matches) {
  int i;
  i = 0;
  while (i < matches) { printf("| "); i++; }
  printf("  %d\n", matches);
}

int main() {
  int matches, n;
  matches = 15 + chance() % 10;
  while (1) {
    show(matches);
    n = ask();
    if (n > matches) n = matches;
    matches = matches - n;
    if (!matches) { printf("That was the last one. You win!\n"); return 0; }
    show(matches);
    n = matches % 4;                    // it leaves you with 4, 8, 12 and so on, if it can
    if (!n) n = 1 + chance() % 3;
    if (n > matches) n = matches;
    printf("I take %d\n", n);
    matches = matches - n;
    if (!matches) { printf("And I have the last one.\n"); return 0; }
  }
}
