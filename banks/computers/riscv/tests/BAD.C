/* One mistake of each kind, by number: tools/test_rvcc.py sees what --run says to them, and what the ROM does. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static int deep(int n) { volatile char a[200]; a[0] = n; return n ? deep(n + 1) + a[0] : 0; }
__attribute__((noinline)) static void show(const char *text) { puts(text); }       /* (the compiler makes a jump of this call, and no call) */
int table[4] = { 1, 2, 3, 4 };
int main(int c, char **v) {
    int *volatile p = 0;
    void (*volatile f)(void) = (void (*)(void))0x8000;
    char *big = malloc(100);
    switch (atoi(v[1])) {
    case 1: *p = 5; break;
    case 2: p = (int *)main; *p = 1; break;
    case 3: p = (int *)main; printf("%d", *p); break;
    case 4: p = (int *)0xFF00; *p = 1; break;
    case 5: f(); break;
    case 6: deep(1); break;
    case 7: p = (int *)(big + 5000); *p = 3; break;
    case 8: strcpy((char *)p, v[0]); break;
    case 9: memcpy((void *)p, "abcdefgh", 8); break;
    case 10: __asm__(".word 0"); break;
    case 11: p = (int *)0x12345678; return *p;
    case 12: for (;;) ;
    case 13: __builtin_trap();
    case 14: printf("%s!\n", (char *)p + 4); break;
    case 15: show((char *)p); break;
    case 16: show("first a good one"); qsort(p, 3, 4, 0); break;
    }
    return 0;
}
