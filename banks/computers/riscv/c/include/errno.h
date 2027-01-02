#ifndef ERRNO_H
#define ERRNO_H
extern int errno;
#define ENOENT 2        /* no such file */
#define EIO 5           /* the card does not do what it should */
#define EBADF 9         /* no such open file */
#define ENOMEM 12
#define ENODEV 19       /* no card */
#define EINVAL 22
#define EMFILE 24       /* more than six files open */
#define ENOSPC 28       /* the folder or the file is full */
#define ERANGE 34
#define ENAMETOOLONG 36 /* more than 12 characters */
#define ENOSYS 38       /* no such service */
#endif
