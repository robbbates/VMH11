/* What printf.c and float.c have in common. */
#include <stdarg.h>
#include <stdio.h>
enum { P_LEFT = 1, P_ZERO = 2, P_PLUS = 4, P_SPACE = 8, P_HASH = 16 };
struct print {
    FILE *file;                 /* where it goes: to this file, */
    char *at, *end;             /*   or, if that is 0, to memory from here to here */
    int count;                  /* how many there would have been */
    int flags, width, precision;        /* of this one %. No precision: -1 */
};
void print_char(struct print *p, char c);
void print_many(struct print *p, char c, int n);
void print_field(struct print *p, const char *sign, const char *digits, int n, int zeros);
void print_float(struct print *p, char c, double v);
