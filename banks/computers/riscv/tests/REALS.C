/* Numbers with a point: see LIBTEST.C for how this is used. */
#include <math.h>
#include <stdio.h>
#include <stdlib.h>

static unsigned seed = 7;
static unsigned any(void) { seed = seed * 1103515245u + 12345u; return seed >> 8 & 0x7FFF; }

int main(void) {
    static const double n[] = { 0, 1, -1, 0.5, 1.5, 2.5, 3.14159265358979, 1e10, 1e-10, 123456789.125, 9.9999999, 99999.95, 0.1, 1e100, 1.7976931348623157e308, 5e-324, 2.2250738585072014e-308, 1e22, 1e23, -0.0, 0.000123456, 999999.5 };
    static const char *const f[] = { "%f", "%.0f", "%.2f", "%10.3f|", "%-10.1f|", "%010.2f", "%+.1f", "%e", "%.0e", "%.15e", "%g", "%.10g", "%G", "%.3g", "%#.3g", "%.17g", "%E" };
    for (unsigned i = 0; i < sizeof f / sizeof *f; i++) {
        for (unsigned k = 0; k < sizeof n / sizeof *n; k++) { printf(f[i], n[k]); putchar(' '); }
        putchar('\n');
    }
    for (int i = 0; i < 40; i++) { double v = any() / 7.0 * (any() - 16384) / (any() + 1.0); printf("%.3f %.17g %g\n", v, v, v * 1e-20); }
    printf("%.17g %.17g %.17g %g\n", atof("3.25"), strtod("-12.5e2x", 0), strtod("  1e3", 0), strtod(".5", 0));
    printf("%.6f %.6f %.6f %.6f %.6f %.6f\n", sqrt(2), sin(1), cos(1), exp(1), log(10), floor(-2.5));
    double d; float g; printf("%d", sscanf("1.5 2.25e1", "%lf %f", &d, &g)); printf(" %g %g\n", d, g);
    return 0;
}
