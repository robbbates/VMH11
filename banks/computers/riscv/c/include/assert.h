#undef assert
#ifdef NDEBUG
#define assert(x) ((void)0)
#else
void assert_failed(const char *what, const char *file, int line) __attribute__((noreturn));
#define assert(x) ((x) ? (void)0 : assert_failed(#x, __FILE__, __LINE__))
#endif
