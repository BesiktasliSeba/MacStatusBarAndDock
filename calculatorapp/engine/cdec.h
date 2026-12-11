// cdec: decimal floating point for the Calculator (plain C99, shared by an iOS 9 port, the iPadOS 15-17 app and the Mac unit tests).
// A value is sign x coefficient x 10^exp with up to CD_MAXD decimal digits: no binary float artefacts (0.1 + 0.2 = 0.3 exactly).
// + - x / round to CD_PREC digits (34, like IEEE decimal128); functions and constants are computed with guard digits and rounded
// to CD_FPREC (32), so their last digits are right and results like asin(0.5) in degrees come out as exactly 30.
#ifndef CDEC_H
#define CDEC_H
#include <stdint.h>

#define CD_MAXD 64     // coefficient digits a value can hold (internal working precision is at most this)
#define CD_PREC 34     // + - x / precision
#define CD_FPREC 32    // functions and constants
#define CD_EMAX 9999   // |x| >= 10^10000 is "Not a number"; |x| < 10^-9999 becomes 0

typedef struct cdec {
    uint8_t nan;       // 1 = Not a number (domain error, overflow, division by zero)
    uint8_t neg;       // sign (a zero is negative only when negated on purpose: -0 while typing)
    uint8_t n;         // digits in d (0 = zero)
    uint8_t inexact;   // the value went through a rounding (or a function / constant): used by the cancellation rule of cd_add
    int32_t exp;       // value = d[0]d[1]...d[n-1] x 10^exp (d[0] != 0, d[n-1] != 0)
    uint8_t d[CD_MAXD];
} cdec;

// construction
cdec cd_zero(void);
cdec cd_nan(void);
cdec cd_int(int64_t v);
cdec cd_u64(uint64_t v);
// "123.45", "-1.5e-3", "  +7e+10 ": 1 = ok (rounded to CD_PREC digits), 0 = not a number string
int cd_parse(const char *s, cdec *out);

// queries
static inline int cd_isnan(const cdec *x) { return x->nan; }
static inline int cd_iszero(const cdec *x) { return !x->nan && x->n == 0; }
int cd_isint(const cdec *x);
int cd_cmp(const cdec *a, const cdec *b);      // -1 0 1 (NaN compares as 0)
int cd_cmpabs(const cdec *a, const cdec *b);
int cd_sciexp(const cdec *x);                   // position of the leading digit: 1234 -> 3, 0.05 -> -2
double cd_to_double(const cdec *x);
int cd_to_i64(const cdec *x, int64_t *out);     // truncates toward zero; 0 if out of range or NaN
uint64_t cd_to_u64_wrap(const cdec *x);         // integer part modulo 2^64 (negatives as two's complement): Programmer mode
int cd_mod_small(const cdec *integer, int m);   // integer mod m (0..m-1, also for negatives)

// arithmetic (CD_PREC). cd_add / cd_sub return exactly 0 when an inexact operand cancels beyond 31 digits
// (1 / 3 x 3 - 1 = 0, not -1e-34), but keep exact cancellations ((1e16+1)(1e16-1) - 1e32 = -1).
cdec cd_neg(cdec x);
cdec cd_abs(cdec x);
cdec cd_add(cdec a, cdec b);
cdec cd_sub(cdec a, cdec b);
cdec cd_mul(cdec a, cdec b);
cdec cd_div(cdec a, cdec b);
cdec cd_round_digits(cdec x, int digits);       // round half away from zero to digits significant digits
cdec cd_trunc(cdec x);                          // toward zero

// functions (CD_FPREC; Not a number on domain errors). deg != 0: angles in degrees.
cdec cd_pi(void);
cdec cd_e(void);
cdec cd_sqrt(cdec x);
cdec cd_cbrt(cdec x);
cdec cd_root(cdec x, cdec n);                   // n-th root (odd roots of negatives are real)
cdec cd_exp(cdec x);
cdec cd_ln(cdec x);
cdec cd_log10(cdec x);
cdec cd_log2(cdec x);
cdec cd_logb(cdec x, cdec base);
cdec cd_pow(cdec x, cdec y);
cdec cd_pow10(cdec x);
cdec cd_sin(cdec x, int deg);
cdec cd_cos(cdec x, int deg);
cdec cd_tan(cdec x, int deg);
cdec cd_asin(cdec x, int deg);
cdec cd_acos(cdec x, int deg);
cdec cd_atan(cdec x, int deg);
cdec cd_sinh(cdec x);
cdec cd_cosh(cdec x);
cdec cd_tanh(cdec x);
cdec cd_asinh(cdec x);
cdec cd_acosh(cdec x);
cdec cd_atanh(cdec x);
cdec cd_fact(cdec x);                           // n! exactly for integers (up to 3248!), Gamma(x+1) otherwise
cdec cd_rand(uint64_t r);                       // 16 random digits in [0, 1) from r

// text
// Display form: at most maxsig significant digits (rounded half away from zero), at most maxchars characters
// (grouping included), fixed notation when it fits, else 1.2345e16 / 1.5e-9. group = NULL or "" for no grouping.
// Returns the length; "Not a number" for NaN.
int cd_format(const cdec *x, int maxsig, int maxchars, const char *group, const char *dec, char *out, int outsz);
// Every digit, for saving and tests: "-1.2345e-7" style (round-trips through cd_parse up to CD_PREC digits).
void cd_tostr(const cdec *x, char *out, int outsz);

#endif
