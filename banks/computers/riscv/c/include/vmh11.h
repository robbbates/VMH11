/* What VMH11 has and other machines have not: keys at once, the screen, a wait, the folder on the card. */
#ifndef VMH11_H
#define VMH11_H

/* ---- keys */
int key_get(void);                      /* wait for a key, and give it. It is not shown, and Enter is not needed (Enter itself is 13) */
int key_waits(void);                    /* 1 if a key has been pressed and not been taken yet. This does not wait */
#define KEY_UP    256                   /* key_read puts an arrow's three characters together */
#define KEY_DOWN  257
#define KEY_RIGHT 258
#define KEY_LEFT  259
int key_read(void);                     /* as key_get, and an arrow is one of the four above */

/* ---- the screen: 24 rows of 80, and the upper left is 1, 1. These are only the commands that the page's terminal and a Picoterm both know */
void screen_clear(void);                /* empty, and the cursor at 1, 1 */
void screen_at(int row, int column);    /* the cursor goes there */
void screen_line_end(void);             /* the rest of this row is empty */
void screen_cursor(int on);
void screen_reverse(int on);            /* dark letters on light. Never let anything depend on it */
void screen_row_in(void);               /* an empty row comes in here, and what is below moves down */
void screen_row_out(void);              /* this row goes, and what is below moves up */

/* ---- time */
void wait_ms(int ms);                   /* so many thousandths of a second. There is no clock: the ROM counts its own steps */
unsigned chance(void);                  /* 0 to 65,535, by how long the keys so far have taken to come: srand(chance()) */

/* ---- the card's folder C */
struct folder_entry {
    char name[13];
    unsigned char length[3];            /* lowest byte first */
};
int folder_entry(int n, struct folder_entry *to);       /* file number n, 1 to 255. Gives 1, or 0 if there is none with that number, or -1 if there is no card */

/* ---- memory */
unsigned memory_left(void);             /* bytes between what the program uses and its stack */

/* ---- The services as they are. The numbers are in banks/computers/riscv/system.asm */
static inline long vmh11_call(long number, long a, long b, long c) {
    register long a0 __asm__("a0") = a, a1 __asm__("a1") = b, a2 __asm__("a2") = c, a7 __asm__("a7") = number;
    __asm__ volatile("ecall" : "+r"(a0) : "r"(a1), "r"(a2), "r"(a7) : "memory");
    return a0;
}
#endif
