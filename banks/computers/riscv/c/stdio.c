/* <stdio.h>: files, and the terminal as three of them. printf is in printf.c, and scanf in scanf.c.

   A file has a place for 512 bytes, a sector of the card, and for one job at a time: for bytes that have been read and not been asked for yet, or for bytes that wait to be
   written. Without that, each getc would be a service of its own. The terminal's output waits for the end of a line, or until somebody asks for a key. */
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "vmh11.h"
#include "file.h"

static char in[128], out[128];
static struct file in_ = { .fd = 0, .mode = F_READ | F_TEXT, .room = in, .size = sizeof in },
    out_ = { .fd = 1, .mode = F_WRITE | F_LINE, .room = out, .size = sizeof out },
    err_ = { .fd = 2, .mode = F_WRITE | F_LINE, .room = out, .size = 0 };       /* (nothing waits in this one) */
FILE *const stdin = &in_, *const stdout = &out_, *const stderr = &err_;
static struct file *files;                      /* the open ones of the card, in a list: for the end */

/* ---- write what waits */
static int out_now(FILE *f) {
    int n = f->at;
    f->at = 0;
    if (!(f->mode & F_WROTE) || !n) return 0;
    if (write(f->fd, f->room, n) != n) { f->mode |= F_ERROR; return EOF; }
    return 0;
}
extern void (*before_keys)(void), (*before_end)(void);          /* in start.c */
static void screen_now(void) { out_now(stdout); }
static void end(void) { screen_now(); while (files) fclose(files); }

static void put_raw(FILE *f, char c) {
    if (!f->size) { if (f->fd == 2) screen_now(); write(f->fd, &c, 1); return; }
    if (f->at == f->size) out_now(f);
    f->room[f->at++] = c;
}
/* From reading to writing: the card goes back to where the program has got to */
static int to_write(FILE *f) {
    if (!(f->mode & F_WRITE)) { f->mode |= F_ERROR; errno = EBADF; return EOF; }
    if (!(f->mode & F_WROTE)) {
        if (f->n > f->at) lseek(f->fd, f->at - f->n, SEEK_CUR);
        f->at = f->n = 0;
        f->mode |= F_WROTE;
        before_keys = screen_now; before_end = end;
    }
    return 0;
}
int fputc(int c, FILE *f) {
    if (to_write(f)) return EOF;
    if (c == '\n' && f->mode & F_TEXT) put_raw(f, '\r');
    put_raw(f, c);
    if (c == '\n' && f->mode & F_LINE) out_now(f);
    return f->mode & F_ERROR ? EOF : (unsigned char)c;
}
int putc(int c, FILE *f) { return fputc(c, f); }
int putchar(int c) { return fputc(c, stdout); }
/* Many letters, as printf and fputs have them. What stands between two ends of lines goes over in one loop, 8 instructions a letter where fputc takes some 50 */
void put_many(FILE *f, const char *s, size_t n) {
    if (!f->size) { if (f->fd == 2) screen_now(); write(f->fd, s, n); return; }
    if (to_write(f)) return;
    while (n) {
        char *to = f->room + f->at, *end = f->room + f->size;
        while (n && to < end && *s != '\n') { *to++ = *s++; n--; }
        f->at = to - f->room;
        if (!n) return;
        if (*s == '\n') { fputc('\n', f); s++; n--; } else out_now(f);
    }
}
int fputs(const char *s, FILE *f) { put_many(f, s, strlen(s)); return f->mode & F_ERROR ? EOF : 0; }
int puts(const char *s) { return fputs(s, stdout) == EOF ? EOF : putchar('\n'); }

/* ---- read */
static int get_raw(FILE *f) {
    if (f->at == f->n) {
        if (f->fd == 0) screen_now();
        int n = read(f->fd, f->room, f->size);
        f->at = f->n = 0;
        if (n <= 0) { f->mode |= n ? F_ERROR : F_END; return EOF; }
        f->n = n;
    }
    return (unsigned char)f->room[f->at++];
}
int fgetc(FILE *f) {
    if (!(f->mode & F_READ)) { f->mode |= F_ERROR; errno = EBADF; return EOF; }
    if (f->mode & F_WROTE) { out_now(f); f->mode &= ~F_WROTE; }
    if (f->back) { int c = f->back - 1; f->back = 0; return c; }
    int c = get_raw(f);
    if (c == '\r' && f->mode & F_TEXT) {        /* CR LF is one \n, and a CR alone stays what it is */
        int d = get_raw(f);
        if (d == '\n') return d;
        if (d != EOF) f->at--;
    }
    return c;
}
int getc(FILE *f) { return fgetc(f); }
int getchar(void) { return fgetc(stdin); }
int ungetc(int c, FILE *f) { if (c == EOF || f->back) return EOF; f->back = (unsigned char)c + 1; f->mode &= ~F_END; return c; }
char *fgets(char *to, int size, FILE *f) {
    char *p = to;
    while (--size > 0) {
        int c = fgetc(f);
        if (c == EOF) break;
        *p++ = c;
        if (c == '\n') break;
    }
    if (p == to) return 0;
    *p = 0;
    return to;
}

/* ---- many bytes at once. Whole sectors of a file that is no text go straight to where they belong */
size_t fread(void *to, size_t size, size_t n, FILE *f) {
    size_t want = size * n, got = 0;
    char *p = to;
    while (got < want) {
        if (!(f->mode & (F_TEXT | F_WROTE)) && f->mode & F_READ && !f->back) {
            size_t here = f->n - f->at, rest = want - got;
            if (!here && rest >= 512) {
                int r = read(f->fd, p + got, rest & ~511);
                if (r <= 0) { f->mode |= r ? F_ERROR : F_END; break; }
                got += r;
                continue;
            }
            if (here) {
                if (here > rest) here = rest;
                memcpy(p + got, f->room + f->at, here);
                f->at += here; got += here;
                continue;
            }
        }
        int c = fgetc(f);
        if (c == EOF) break;
        p[got++] = c;
    }
    return size ? got / size : 0;
}
size_t fwrite(const void *from, size_t size, size_t n, FILE *f) {
    size_t all = size * n, done = 0;
    const char *p = from;
    if (!all || to_write(f)) return 0;
    while (done < all && !(f->mode & F_ERROR)) {
        if (f->mode & (F_TEXT | F_LINE)) { fputc(p[done++], f); continue; }
        if (f->at == f->size) out_now(f);
        size_t here = f->size - f->at;
        if (here > all - done) here = all - done;
        memcpy(f->room + f->at, p + done, here);
        f->at += here; done += here;
    }
    return f->mode & F_ERROR ? 0 : done / size;
}

/* ---- files of the card */
FILE *fopen(const char *name, const char *mode) {
    int plus = !!strchr(mode, '+'), flags = plus ? O_RDWR : *mode == 'r' ? O_RDONLY : O_WRONLY;
    if (*mode == 'w') flags |= O_CREAT | O_TRUNC;
    if (*mode == 'a') flags |= O_CREAT | O_APPEND;
    struct file *f = malloc(sizeof *f + 512);
    if (!f) { errno = ENOMEM; return 0; }
    int fd = open(name, flags);
    if (fd < 0) { free(f); return 0; }
    *f = (struct file){ .fd = fd, .room = (char *)(f + 1), .size = 512, .next = files,
        .mode = (*mode == 'r' || plus ? F_READ : 0) | (*mode != 'r' || plus ? F_WRITE : 0) | (strchr(mode, 'b') ? 0 : F_TEXT) };
    return files = f;
}
int fflush(FILE *f) { if (!f) { screen_now(); for (f = files; f; f = f->next) out_now(f); return 0; } return out_now(f); }
int fclose(FILE *f) {
    int r = out_now(f);
    if (f->mode & F_ERROR) r = EOF;
    if (f->fd < 3) return r;
    if (close(f->fd)) r = EOF;
    for (struct file **at = &files; *at; at = &(*at)->next) if (*at == f) { *at = f->next; break; }
    free(f);
    return r;
}
int fseek(FILE *f, long by, int from) {
    if (f->mode & F_WROTE) out_now(f);
    else if (from == SEEK_CUR) by -= f->n - f->at + !!f->back;
    f->at = f->n = f->back = 0;
    f->mode &= ~(F_END | F_WROTE);
    return lseek(f->fd, by, from) < 0 ? -1 : 0;
}
long ftell(FILE *f) {
    long at = lseek(f->fd, 0, SEEK_CUR);
    return at < 0 ? -1 : f->mode & F_WROTE ? at + f->at : at - (f->n - f->at) - !!f->back;
}
void rewind(FILE *f) { fseek(f, 0, SEEK_SET); clearerr(f); }
int feof(FILE *f) { return !!(f->mode & F_END); }
int ferror(FILE *f) { return !!(f->mode & F_ERROR); }
void clearerr(FILE *f) { f->mode &= ~(F_END | F_ERROR); }
int remove(const char *name) { return unlink(name); }
void perror(const char *s) { fprintf(stderr, "%s: %s\n", s, strerror(errno)); }
