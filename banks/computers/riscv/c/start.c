/* Where a program begins, and where it ends. */
#include <stdlib.h>
#include <unistd.h>
#include "vmh11.h"

int main(int argc, char **argv);
/* stdio.c puts two of its functions here when something is first written. Were they called by their names, every program would have them in it, for the linker keeps what is named */
void (*before_keys)(void), (*before_end)(void);

/* The ROM has set sp already, and a0 points at what was typed in the list: the program's name, and what follows it */
__attribute__((section(".start"), naked, noreturn)) void _start(void) { __asm__("tail begin"); }

__attribute__((used, noreturn)) void begin(char *line) {
    static char *argv[16];
    int argc = 0;
    for (;;) {                                  /* cut it at its spaces */
        while (*line == ' ') *line++ = 0;
        if (!*line || argc == 15) break;
        argv[argc++] = line;
        while (*line && *line != ' ') line++;
    }
    if (!argc) argv[argc++] = line;             /* (it came from the PC, and nothing was typed) */
    exit(main(argc, argv));
}

void exit(int code) {
    if (before_end) before_end();
    _exit(code);
}
void _exit(int code) { for (;;) vmh11_call(93, code, 0, 0); }
