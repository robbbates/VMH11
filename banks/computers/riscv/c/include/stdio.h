#ifndef STDIO_H
#define STDIO_H
#include <stddef.h>
#include <stdarg.h>

typedef struct file FILE;
extern FILE *const stdin, *const stdout, *const stderr;
#define EOF (-1)
#define BUFSIZ 512
#define SEEK_SET 0
#define SEEK_CUR 1
#define SEEK_END 2

int printf(const char *format, ...) __attribute__((format(printf, 1, 2)));
int fprintf(FILE *f, const char *format, ...) __attribute__((format(printf, 2, 3)));
int sprintf(char *to, const char *format, ...) __attribute__((format(printf, 2, 3)));
int snprintf(char *to, size_t size, const char *format, ...) __attribute__((format(printf, 3, 4)));
int vprintf(const char *format, va_list);
int vfprintf(FILE *f, const char *format, va_list);
int vsprintf(char *to, const char *format, va_list);
int vsnprintf(char *to, size_t size, const char *format, va_list);
int scanf(const char *format, ...) __attribute__((format(scanf, 1, 2)));
int fscanf(FILE *f, const char *format, ...) __attribute__((format(scanf, 2, 3)));
int sscanf(const char *from, const char *format, ...) __attribute__((format(scanf, 2, 3)));

int putchar(int c);
int puts(const char *s);
int getchar(void);
int getc(FILE *f);
int fgetc(FILE *f);
int ungetc(int c, FILE *f);
char *fgets(char *to, int size, FILE *f);
int putc(int c, FILE *f);
int fputc(int c, FILE *f);
int fputs(const char *s, FILE *f);

/* "r" "w" "a", with + and b. Without b it is a text: the card's texts have CR LF at the end of a line, and a program sees \n */
FILE *fopen(const char *name, const char *mode);
int fclose(FILE *f);
int fflush(FILE *f);
size_t fread(void *to, size_t size, size_t n, FILE *f);
size_t fwrite(const void *from, size_t size, size_t n, FILE *f);
int fseek(FILE *f, long by, int from);
long ftell(FILE *f);
void rewind(FILE *f);
int feof(FILE *f);
int ferror(FILE *f);
void clearerr(FILE *f);
int remove(const char *name);
void perror(const char *s);
#endif
