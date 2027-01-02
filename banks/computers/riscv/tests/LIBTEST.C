/* The C library, from printf to fseek. tools/test_rvcc.py compiles this for the PC with the PC's own library, and for VMH11 with ours: both have to say the same. */
#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static unsigned seed = 7;
static unsigned any(void) { seed = seed * 1103515245u + 12345u; return seed >> 8 & 0x7FFF; }
static int up(const void *a, const void *b) { return *(const int *)a - *(const int *)b; }

static void numbers(void) {
    static const int n[] = { 0, 1, -1, 42, -42, 2147483647, -2147483647 - 1, 65536 };
    static const char *const f[] = { "%d", "%5d", "%-5d|", "%05d", "%+d", "% d", "%.3d", "%8.3d", "%-8.3d|", "%u", "%x", "%X", "%#x", "%08x", "%o", "%#o", "%+05d", "%.0d", "%hd", "%hhd" };
    for (unsigned i = 0; i < sizeof f / sizeof *f; i++) {
        for (unsigned k = 0; k < sizeof n / sizeof *n; k++) { printf(f[i], n[k]); putchar(' '); }
        putchar('\n');
    }
    printf("%lld %llu %llx %20lld|%-20lld|\n", -9223372036854775807LL - 1, 18446744073709551615ULL, 0x123456789ABCDEFULL, 10000000000LL, -10000000000LL);
    printf("%c%c%3c|%-3c|%%|%s|%10s|%-10s|%.2s|%*d|%-*d|%.*s\n", 'a', 'b', 'c', 'd', "text", "right", "left", "cut", 6, 7, 6, 7, 3, "abcdef");
    char t[10];
    int r = snprintf(t, sizeof t, "%s", "longer than that");
    printf("%d %s\n", r, t);
    printf("%d\n", sprintf(t, "%d", 1234));
    fprintf(stdout, "%ld %lu %zu\n", -5L, 5UL, sizeof t);
}
static void texts(void) {
    char a[40] = "one", b[40], *end;
    strcat(a, " two"); strncat(a, " three four", 6); strcpy(b, a);
    printf("%s|%d|%d|%d|%d\n", b, (int)strlen(a), strcmp(a, b), strcmp("a", "b") < 0, strncmp("abcd", "abxx", 2));
    printf("%s|%s|%s|%d\n", strchr(a, 't'), strrchr(a, 't'), strstr(a, "thr"), strstr(a, "no") == 0);
    printf("%d %d %s\n", (int)strspn("aabbc", "ab"), (int)strcspn("hello, you", ", "), strpbrk("key=value", "=:"));
    strncpy(b, "xyz", 10); printf("%d %s\n", b[9], b);
    for (char *p = strtok(strcpy(b, ",a,,bc;d "), ",; "); p; p = strtok(0, ",; ")) printf("[%s]", p);
    for (int i = 0; i < 40; i++) b[i] = i;
    memmove(b + 3, b, 30); for (int i = 0; i < 40; i++) printf(" %d", b[i]);
    for (int i = 0; i < 40; i++) b[i] = i;
    memmove(b, b + 3, 30); for (int i = 0; i < 40; i++) printf(" %d", b[i]);
    memset(b, 7, 5); memset(b + 7, 9, 1); for (int i = 0; i < 10; i++) printf(" %d", b[i]);
    printf("\n%d %d %d\n", memcmp("abc", "abd", 3) < 0, memcmp("abc", "abd", 2), (int)((char *)memchr("hello", 'l', 5) - (char *)0 != 0));
    printf("%ld %ld %lx %ld %ld %lu\n", strtol(" -12x", &end, 10), strtol("0x1F", 0, 0), strtoul("ffffffff", 0, 16), strtol("077", 0, 0), strtol("z", 0, 36), strtoul("101", 0, 2));
    printf("%s %d %d %c%c\n", end, atoi("99bottles"), abs(-4), toupper('q'), tolower('Q'));
    for (int c = 0; c < 128; c++) printf("%d", !!isalpha(c) + 2 * !!isdigit(c) + 4 * !!isspace(c) + 8 * !!ispunct(c) + 16 * !!isxdigit(c) + 32 * !!isprint(c));
    putchar('\n');
}
static void memory(void) {
    char *p[40] = { 0 }; int size[40] = { 0 }, bad = 0;
    for (int i = 0; i < 1500; i++) {
        int k = any() % 40;
        if (p[k]) { for (int j = 0; j < size[k]; j++) if (p[k][j] != (char)(k + j)) bad++; }
        if (p[k] && any() & 1) { free(p[k]); p[k] = 0; continue; }
        int n = any() % 300 + 1, from = p[k] ? size[k] < n ? size[k] : n : 0;
        p[k] = realloc(p[k], n); size[k] = n;
        if (!p[k] || (size_t)p[k] & 7) { bad++; break; }
        for (int j = 0; j < from; j++) if (p[k][j] != (char)(k + j)) bad++;
        for (int j = 0; j < n; j++) p[k][j] = k + j;
    }
    for (int k = 0; k < 40; k++) free(p[k]);
    int *c = calloc(50, 4), sum = 0; for (int i = 0; i < 50; i++) sum += c[i];
    for (int i = 0; i < 50; i++) c[i] = any() - 16000;
    qsort(c, 50, sizeof *c, up);
    for (int i = 1; i < 50; i++) if (c[i - 1] > c[i]) bad++;
    int key = c[17];
    printf("memory %d %d %d\n", bad, sum, *(int *)bsearch(&key, c, 50, 4, up) == key);
    free(c);
}
static void files(void) {
    char line[80]; int a, b, n; char word[20];
    FILE *f = fopen("T.TXT", "w");
    for (int i = 0; i < 200; i++) fprintf(f, "line %d of 200\n", i);
    printf("close %d\n", fclose(f));
    f = fopen("T.TXT", "r");
    for (n = 0; fgets(line, sizeof line, f); n++) if (n % 50 == 0) printf("%s", line);
    printf("%d %d %d\n", n, !!feof(f), ferror(f)); fclose(f);
    f = fopen("T.TXT", "a"); fputs("7 8 nine\n", f); fclose(f);
    f = fopen("T.TXT", "r"); n = 0; int last = 0, c; while ((c = getc(f)) != EOF) { n++; if (c != '\n') last = c; } printf("%d %c\n", n, last);
    rewind(f); printf("%d ", fscanf(f, "%19s %d of %d", word, &a, &b)); printf("%s %d %d\n", word, a, b); fclose(f);
    f = fopen("T.BIN", "w+b"); short row[1000]; for (int i = 0; i < 1000; i++) row[i] = i * 7;
    n = fwrite(row, 2, 1000, f); printf("%d %ld\n", n, ftell(f));
    fseek(f, 1500, SEEK_SET); n = getc(f); printf("%d %ld", n, ftell(f)); fseek(f, -2, SEEK_CUR); printf(" %ld", ftell(f)); fseek(f, -10, SEEK_END); printf(" %ld\n", ftell(f));
    fseek(f, 600, SEEK_SET); fwrite("XYZ", 1, 3, f); rewind(f); memset(row, 0, sizeof row);
    n = fread(row, 2, 1000, f); unsigned sum = 0; for (int i = 0; i < 1000; i++) sum = sum * 31 + (unsigned short)row[i];
    printf("%d %x %d\n", n, sum, (int)fread(row, 2, 1, f)); fclose(f);
    n = remove("T.BIN"); printf("%d %d\n", n, fopen("T.BIN", "rb") == 0);
    printf("%d", sscanf("12 -7 0x1f word c", "%d %d %x %s %c", &a, &b, (unsigned *)&n, word, line)); printf(" %d %d %d %s %c\n", a, b, n, word, line[0]);
    remove("T.TXT");
}
int main(void) {
    numbers(); texts(); memory(); files();
    return 7;
}
