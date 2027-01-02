#ifndef UNISTD_H
#define UNISTD_H
#include <stddef.h>
typedef long ssize_t;
typedef long off_t;
ssize_t read(int file, void *to, size_t n);
ssize_t write(int file, const void *from, size_t n);
off_t lseek(int file, off_t by, int from);
int close(int file);
int unlink(const char *name);
void *sbrk(long by);
void _exit(int code) __attribute__((noreturn));
#endif
