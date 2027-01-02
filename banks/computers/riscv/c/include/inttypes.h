/* How printf writes an int32_t and its kin: printf("%" PRId32, x). clang makes it an int, and GCC a long, and both have 32 bits. */
#ifndef INTTYPES_H
#define INTTYPES_H
#include <stdint.h>
#ifdef __clang__
#define PRI32 ""
#else
#define PRI32 "l"
#endif
#define PRId8  "d"
#define PRIu8  "u"
#define PRIx8  "x"
#define PRId16 "d"
#define PRIu16 "u"
#define PRIx16 "x"
#define PRId32 PRI32 "d"
#define PRIu32 PRI32 "u"
#define PRIx32 PRI32 "x"
#define PRIX32 PRI32 "X"
#define PRId64 "lld"
#define PRIu64 "llu"
#define PRIx64 "llx"
#endif
