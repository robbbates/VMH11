/* Guess a number. It shows how to have another one each time, and how to read a number that somebody types. */
#include <stdio.h>
#include <stdlib.h>
#include "vmh11.h"

static int ask(const char *what) {
    char line[20];
    printf("%s", what);
    if (!fgets(line, sizeof line, stdin)) exit(0);
    return atoi(line);
}

int main(void) {
    printf("I think of a number from 1 to 100. Press a key when I may begin.\n\n");
    key_get();
    srand(chance());                    /* how long it took until the key came: nobody does that twice alike */
    for (;;) {
        int number = rand() % 100 + 1, tries = 0, guess;
        do {
            guess = ask("Your guess? ");
            tries++;
            if (guess < number) printf("   It is more.\n");
            if (guess > number) printf("   It is less.\n");
        } while (guess != number);
        printf("   Yes! %s\n\nAnother one? ", tries == 1 ? "At once!" : tries < 8 ? "That was quick." : "Halve what is left each time, and 7 are always enough.");
        int key = key_get();
        printf("%c\n\n", key);
        if (key != 'y' && key != 'Y') return 0;
    }
}
