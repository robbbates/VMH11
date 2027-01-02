/* What there is to do, in a file on the card: TODO.TXT.
      todo                      shows it
      todo buy a battery        writes one more line into it
      todo -2                   takes the second line out  */
#include <stdio.h>
#include <stdlib.h>

#define MOST 100
static char lines[MOST][128];

static int read_all(void) {
    FILE *f = fopen("TODO.TXT", "r");
    int n = 0;
    if (!f) return 0;                           /* there is no such file yet, so there is nothing to do */
    while (n < MOST && fgets(lines[n], sizeof lines[n], f)) n++;
    fclose(f);
    return n;
}

static FILE *open_to_write(const char *how) {
    FILE *f = fopen("TODO.TXT", how);
    if (!f) {
        printf("TODO.TXT can't be written. Is the card in?\n");
        exit(1);
    }
    return f;
}

int main(int argc, char **argv) {
    int n = read_all();

    if (argc > 1 && argv[1][0] == '-') {        /* -2: write all lines again but this one */
        int gone = atoi(argv[1] + 1);
        if (gone < 1 || gone > n) {
            printf("There is no line %d\n", gone);
            return 1;
        }
        FILE *f = open_to_write("w");
        for (int i = 0; i < n; i++) if (i != gone - 1) fputs(lines[i], f);
        fclose(f);
        printf("Done: %s", lines[gone - 1]);
    } else if (argc > 1) {                      /* words: one more line */
        if (n == MOST) {
            printf("%d things are enough\n", MOST);
            return 1;
        }
        FILE *f = open_to_write("a");
        for (int i = 1; i < argc; i++) fprintf(f, "%s%c", argv[i], i < argc - 1 ? ' ' : '\n');
        fclose(f);
        printf("Number %d\n", n + 1);
    } else {
        for (int i = 0; i < n; i++) printf("%3d  %s", i + 1, lines[i]);
        if (!n) printf("Nothing to do!\n");
    }
    return 0;
}
