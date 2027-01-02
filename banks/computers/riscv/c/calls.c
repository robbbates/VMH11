/* The services, as functions. What a service gives back below 0 is a mistake's number: that goes to errno, and the function gives -1. */
#include <errno.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdio.h>
#include "vmh11.h"

int errno;
static long told(long r) { if (r < 0) { errno = -r; return -1; } return r; }

int open(const char *name, int flags, ...) { return told(vmh11_call(56, 0, (long)name, flags)); }
int close(int file) { return told(vmh11_call(57, file, 0, 0)); }
ssize_t read(int file, void *to, size_t n) { return told(vmh11_call(63, file, (long)to, n)); }
ssize_t write(int file, const void *from, size_t n) { return told(vmh11_call(64, file, (long)from, n)); }
off_t lseek(int file, off_t by, int from) { return told(vmh11_call(62, file, by, from)); }
int unlink(const char *name) { return told(vmh11_call(35, 0, (long)name, 0)); }

/* ---- memory: what the program uses ends at a place that it can move up, as far as the stack lets it. 512 bytes stay for what the stack still wants */
static unsigned stack_now(void) { unsigned sp; __asm__("mv %0, sp" : "=r"(sp)); return sp; }
unsigned memory_left(void) { unsigned end = vmh11_call(214, 0, 0, 0), top = stack_now() - 512; return top > end ? top - end : 0; }
void *sbrk(long by) {
    unsigned end = vmh11_call(214, 0, 0, 0);
    if (by > 0 && (unsigned)by > memory_left()) { errno = ENOMEM; return (void *)-1; }
    if (by) vmh11_call(214, end + by, 0, 0);
    return (void *)end;
}

/* ---- keys and time. What printf has kept goes out first: whoever waits for a key wants to be seen asking */
extern void (*before_keys)(void);               /* in start.c */
static void shown(void) { if (before_keys) before_keys(); }
int key_get(void) { shown(); return vmh11_call(244, 0, 0, 0); }
int key_waits(void) { shown(); return vmh11_call(245, 0, 0, 0); }
void wait_ms(int ms) { shown(); if (ms > 0) vmh11_call(247, ms, 0, 0); }
unsigned chance(void) { return vmh11_call(248, 0, 0, 0); }
int folder_entry(int n, struct folder_entry *to) { return told(vmh11_call(246, n, (long)to, 0)); }

/* An arrow is Escape, [ and a letter. The three come close together, and nobody types as fast: so 50 thousandths of a second tell an arrow from the Escape key */
int key_read(void) {
    int c = key_get();
    if (c != 27) return c;
    for (int i = 0; i < 50 && !key_waits(); i++) wait_ms(1);
    if (!key_waits()) return 27;
    c = key_get();
    if (c != '[' && c != 'O') return c;
    c = key_get();
    return c >= 'A' && c <= 'D' ? c - 'A' + KEY_UP : c;
}
