/* Out of a function that is deep inside others, and back to one that called them all. */
#ifndef SETJMP_H
#define SETJMP_H
typedef long jmp_buf[14];
int setjmp(jmp_buf env) __attribute__((returns_twice));         /* gives 0, and, when longjmp comes back here, what longjmp was given */
void longjmp(jmp_buf env, int value) __attribute__((noreturn));
#endif
