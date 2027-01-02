/* The first program. On the PC:    python rvcc.py HELLO.C --run
   That makes HELLO.RV, and runs it there. Then HELLO.RV goes into the folder C of the card. */
#include <stdio.h>

int main(void) {
    char name[40];
    printf("Hello from a RISC-V that is made of 11 chips, and one of them is the ROM.\nWhat is your name? ");
    if (!fgets(name, sizeof name, stdin)) return 1;
    for (int i = 0; name[i]; i++) if (name[i] == '\n') name[i] = 0;     /* fgets leaves the Enter in it */
    printf("Hello, %s!\n\n", name);
    for (int i = 1; i <= 12; i++) printf("%4d squared is %5d, and 2 to the %2d is %5d\n", i, i * i, i, 1 << i);
    return 0;
}
