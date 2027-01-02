/* These are in the compiler's own library. A double is 64 bits, and the RISC-V here has no instructions for one: see docs/riscv.md for how long they take. */
#ifndef MATH_H
#define MATH_H
#define M_PI 3.14159265358979323846
#define M_E  2.7182818284590452354
#define HUGE_VAL __builtin_huge_val()
#define INFINITY __builtin_inff()
#define NAN __builtin_nanf("")
#define isnan(x) __builtin_isnan(x)
#define isinf(x) __builtin_isinf(x)
double sqrt(double), sin(double), cos(double), tan(double), exp(double), exp2(double), log(double), log2(double), log10(double);
double floor(double), ceil(double), trunc(double), round(double), fabs(double), fmod(double, double), fmin(double, double), fmax(double, double);
float sqrtf(float), sinf(float), cosf(float), tanf(float), expf(float), logf(float), floorf(float), ceilf(float), roundf(float), truncf(float), fabsf(float), fmodf(float, float);
#endif
