/* What a FILE is. Only the library looks into it. */
enum { F_READ = 1, F_WRITE = 2,
       F_TEXT = 4,              /* \n is CR LF on the card */
       F_LINE = 8,              /* what waits goes out at the end of a line */
       F_WROTE = 16,            /* room has bytes that wait to be written, up to at. If not: bytes that were read, n of them, and at is the next one */
       F_END = 32, F_ERROR = 64 };
struct file {
    int fd, mode, at, n, size, back;    /* back: what ungetc gave back, and 1 more. 0: nothing */
    char *room;
    struct file *next;
};
void put_many(FILE *f, const char *s, size_t n);        /* fputs, if the length is known */
