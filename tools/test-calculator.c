// test-calculator.c: headless unit tests for the Calculator's maths engine (cdec) and calculator brain (calc): MacStatusBar&Dock 1.8.9.9 (F43),
// the iPadOS 15-17 Calculator (calculatorapp/engine). The same checks as the iOS 9 port's engine tests (that build runs them on its
// own copy). Mac: tools/test-calculator.sh (clang, ASan + UBSan).
#include "../calculatorapp/engine/cdec.h"
#include "../calculatorapp/engine/calc.h"
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include "test-calculator-ref.h"

static int fails = 0, checks = 0;
#define CHECK(cond, ...) do { checks++; if (!(cond)) { fails++; printf("FAIL %s:%d: ", __FILE__, __LINE__); printf(__VA_ARGS__); printf("\n"); } } while (0)

static cdec P(const char *s) { cdec x; if (!cd_parse(s, &x)) { printf("bad literal %s\n", s); exit(2); } return x; }
static const char *F(cdec x, int maxchars) { static char b[8][96]; static int i; i = (i + 1) & 7; cd_format(&x, 16, maxchars, ",", ".", b[i], 96); return b[i]; }
static const char *T(cdec x) { static char b[8][96]; static int i; i = (i + 1) & 7; cd_tostr(&x, b[i], 96); return b[i]; }

static void fmt_is(cdec x, int maxchars, const char *want, int line) {
    const char *got = F(x, maxchars);
    checks++;
    if (strcmp(got, want)) { fails++; printf("FAIL line %d: format(%s, %d) = \"%s\", want \"%s\"\n", line, T(x), maxchars, got, want); }
}
#define FMT(x, w, s) fmt_is(x, w, s, __LINE__)

static void arithmetic(void) {
    FMT(cd_add(P("0.1"), P("0.2")), 20, "0.3");
    CHECK(!cd_add(P("0.1"), P("0.2")).inexact, "0.1+0.2 exact");
    FMT(cd_mul(P("1.1"), P("1.1")), 20, "1.21");
    FMT(cd_sub(P("1"), P("0.9")), 20, "0.1");
    FMT(cd_mul(P("0.1"), P("3")), 20, "0.3");
    FMT(cd_div(P("2"), P("3")), 24, "0.6666666666666667");
    FMT(cd_div(P("1"), P("7")), 24, "0.1428571428571429");
    FMT(cd_div(P("10"), P("4")), 20, "2.5");
    FMT(cd_div(P("1"), P("3")), 10, "0.33333333");
    // 1/3 x 3 - 1 = 0 (cancellation of rounding noise), but exact cancellations are kept
    FMT(cd_sub(cd_mul(cd_div(P("1"), P("3")), P("3")), P("1")), 20, "0");
    FMT(cd_mul(cd_div(P("1"), P("3")), P("3")), 20, "1");
    FMT(cd_sub(cd_mul(cd_add(P("1e16"), P("1")), cd_sub(P("1e16"), P("1"))), P("1e32")), 20, "-1");
    FMT(cd_sub(cd_add(P("1e20"), P("1")), P("1e20")), 20, "1");
    FMT(cd_sub(cd_mul(cd_sqrt(P("2")), cd_sqrt(P("2"))), P("2")), 20, "0");
    FMT(cd_sub(cd_pi(), P("3.141592653589793")), 24, "2.384626433832795e-16");
    FMT(cd_div(P("1"), P("0")), 20, "Not a number");
    FMT(cd_div(P("0"), P("0")), 20, "Not a number");
    FMT(cd_mul(P("1e5000"), P("1e5000")), 20, "Not a number");
    FMT(cd_mul(P("1e-5000"), P("1e-5000")), 20, "0");
    FMT(cd_add(P("1e-300"), P("1e300")), 20, "1e300");
    FMT(cd_sub(P("5"), P("5")), 20, "0");
    CHECK(!cd_sub(P("5"), P("5")).neg, "5-5 is +0");
    FMT(cd_mul(P("-0.5"), P("0")), 20, "0");
    FMT(cd_add(P("999999999999999.9"), P("0.1")), 24, "1,000,000,000,000,000");
    FMT(cd_add(P("9999999999999999"), P("1")), 24, "1e16");
    FMT(cd_mul(P("123456789"), P("987654321")), 30, "1.219326311126353e17");
    FMT(cd_mul(P("12345678901234567"), P("1")), 30, "1.234567890123457e16");
    int64_t i64; CHECK(cd_to_i64(&(cdec){0}, &i64) && i64 == 0, "to_i64 zero");
    cdec big = P("18446744073709551615");
    CHECK(cd_to_u64_wrap(&big) == 18446744073709551615ULL, "u64 max");
    cdec m1 = P("-1");
    CHECK(cd_to_u64_wrap(&m1) == 18446744073709551615ULL, "-1 wraps");
    cdec pt = P("-7.9");
    CHECK(cd_to_u64_wrap(&pt) == (uint64_t)-7, "-7.9 truncates to -7");
    FMT(cd_u64(18446744073709551615ULL), 40, "1.844674407370955e19");
    cdec k = P("-5"); CHECK(cd_mod_small(&k, 4) == 3, "-5 mod 4");
}

static void formatting(void) {
    FMT(P("0"), 10, "0");
    FMT(cd_neg(P("0")), 10, "-0");
    FMT(P("1234567"), 20, "1,234,567");
    FMT(P("-1234567.25"), 20, "-1,234,567.25");
    FMT(P("0.000001"), 20, "0.000001");
    FMT(P("1e-9"), 10, "1e-9");
    FMT(P("1.2345e-9"), 12, "1.2345e-9");
    FMT(P("123456789012"), 10, "1.23457e11");
    FMT(P("1e100"), 10, "1e100");
    FMT(P("-1.5e-100"), 12, "-1.5e-100");
    FMT(P("0.099999999999999999"), 12, "0.1");
    FMT(P("9.9999999999999999"), 12, "10");
    FMT(P("999999.99999"), 9, "1,000,000");
    FMT(P("0.00014285714285714"), 10, "0.00014286");
    FMT(P("3.14159265358979"), 6, "3.1416");
    FMT(P("2.5"), 20, "2.5");
    FMT(P("0.5"), 3, "0.5");
    char b[64];
    cdec x = P("1234.5");
    cd_format(&x, 16, 20, ".", ",", b, sizeof b);
    CHECK(!strcmp(b, "1.234,5"), "european separators: %s", b);
    cd_format(&x, 16, 20, "", ".", b, sizeof b);
    CHECK(!strcmp(b, "1234.5"), "no grouping: %s", b);
}

static cdec call(const char *f, cdec a, cdec b, int deg) {
    if (!strcmp(f, "sqrt")) return cd_sqrt(a);
    if (!strcmp(f, "cbrt")) return cd_cbrt(a);
    if (!strcmp(f, "exp")) return cd_exp(a);
    if (!strcmp(f, "ln")) return cd_ln(a);
    if (!strcmp(f, "log10")) return cd_log10(a);
    if (!strcmp(f, "log2")) return cd_log2(a);
    if (!strcmp(f, "pow")) return cd_pow(a, b);
    if (!strcmp(f, "root")) return cd_root(a, b);
    if (!strcmp(f, "sin")) return cd_sin(a, deg);
    if (!strcmp(f, "cos")) return cd_cos(a, deg);
    if (!strcmp(f, "tan")) return cd_tan(a, deg);
    if (!strcmp(f, "asin")) return cd_asin(a, deg);
    if (!strcmp(f, "acos")) return cd_acos(a, deg);
    if (!strcmp(f, "atan")) return cd_atan(a, deg);
    if (!strcmp(f, "sinh")) return cd_sinh(a);
    if (!strcmp(f, "cosh")) return cd_cosh(a);
    if (!strcmp(f, "tanh")) return cd_tanh(a);
    if (!strcmp(f, "asinh")) return cd_asinh(a);
    if (!strcmp(f, "acosh")) return cd_acosh(a);
    if (!strcmp(f, "atanh")) return cd_atanh(a);
    if (!strcmp(f, "fact")) return cd_fact(a);
    printf("unknown %s\n", f); exit(2);
}

static void functions(void) {
    int n = (int)(sizeof REF / sizeof REF[0]);
    cdec tol = P("1e-30");
    for (int i = 0; i < n; i++) {
        cdec a = P(REF[i].a), b = REF[i].b ? P(REF[i].b) : cd_zero();
        cdec r = call(REF[i].f, a, b, REF[i].deg);
        checks++;
        if (!strcmp(REF[i].want, "nan")) {
            if (!cd_isnan(&r)) { fails++; printf("FAIL %s(%s%s%s)%s = %s, want Not a number\n", REF[i].f, REF[i].a, REF[i].b ? ", " : "", REF[i].b ? REF[i].b : "", REF[i].deg ? " deg" : "", T(r)); }
            continue;
        }
        cdec w = P(REF[i].want);
        cdec err = cd_abs(cd_sub(r, w));
        cdec rel = cd_iszero(&w) ? err : cd_div(err, cd_abs(w));
        if (cd_isnan(&r) || cd_cmp(&rel, &tol) > 0) {
            fails++;
            printf("FAIL %s(%s%s%s)%s = %s, want %s (rel err %s)\n", REF[i].f, REF[i].a, REF[i].b ? ", " : "", REF[i].b ? REF[i].b : "", REF[i].deg ? " deg" : "", T(r), REF[i].want, T(rel));
        }
    }
    // exact and special values
    FMT(cd_sin(P("30"), 1), 20, "0.5");
    FMT(cd_cos(P("60"), 1), 20, "0.5");
    FMT(cd_cos(P("90"), 1), 20, "0");
    FMT(cd_sin(P("180"), 1), 20, "0");
    FMT(cd_sin(P("-90"), 1), 20, "-1");
    FMT(cd_sin(P("450"), 1), 20, "1");
    FMT(cd_tan(P("45"), 1), 20, "1");
    FMT(cd_tan(P("90"), 1), 20, "Not a number");
    FMT(cd_tan(P("-270"), 1), 20, "Not a number");
    FMT(cd_sin(cd_pi(), 0), 20, "0");
    FMT(cd_cos(cd_div(cd_pi(), P("2")), 0), 20, "0");
    FMT(cd_tan(cd_div(cd_pi(), P("4")), 0), 20, "1");
    FMT(cd_cos(cd_pi(), 0), 20, "-1");
    FMT(cd_sin(cd_mul(cd_pi(), P("1000")), 0), 20, "0");
    FMT(cd_asin(P("0.5"), 1), 20, "30");
    FMT(cd_acos(P("0.5"), 1), 20, "60");
    FMT(cd_atan(P("1"), 1), 20, "45");
    FMT(cd_asin(P("1"), 1), 20, "90");
    FMT(cd_acos(P("-1"), 1), 20, "180");
    FMT(cd_acos(P("1"), 0), 20, "0");
    FMT(cd_asin(P("1.5"), 0), 20, "Not a number");
    FMT(cd_asin(P("1"), 0), 24, "1.570796326794897");
    FMT(cd_sqrt(P("2")), 24, "1.414213562373095");
    FMT(cd_sqrt(P("16")), 20, "4");
    CHECK(!cd_sqrt(P("16")).inexact, "sqrt 16 exact");
    FMT(cd_sqrt(P("0.0001")), 20, "0.01");
    FMT(cd_sqrt(P("-1")), 20, "Not a number");
    FMT(cd_cbrt(P("-27")), 20, "-3");
    FMT(cd_root(P("27"), P("3")), 20, "3");
    FMT(cd_root(P("-32"), P("5")), 20, "-2");
    FMT(cd_root(P("16"), P("4")), 20, "2");
    FMT(cd_root(P("-16"), P("4")), 20, "Not a number");
    FMT(cd_root(P("5"), P("0")), 20, "Not a number");
    FMT(cd_pow(P("2"), P("10")), 20, "1,024");
    FMT(cd_pow(P("2"), P("0.5")), 24, "1.414213562373095");
    FMT(cd_pow(P("-2"), P("3")), 20, "-8");
    FMT(cd_pow(P("-8"), P("0.5")), 20, "Not a number");
    FMT(cd_pow(P("0"), P("0")), 20, "1");
    FMT(cd_pow(P("0"), P("-1")), 20, "Not a number");
    FMT(cd_pow(P("4"), P("0.5")), 20, "2");
    FMT(cd_pow(P("1.1"), P("2")), 20, "1.21");
    FMT(cd_pow(P("10"), P("-3")), 20, "0.001");
    FMT(cd_pow(P("2"), P("-1")), 20, "0.5");
    FMT(cd_pow(P("-1"), P("1e30")), 20, "1");
    FMT(cd_pow(P("-1"), P("100000000001")), 20, "-1");
    FMT(cd_pow(P("10"), P("20000")), 20, "Not a number");
    FMT(cd_pow(P("10"), P("-20000")), 20, "0");
    FMT(cd_pow10(P("3")), 20, "1,000");
    FMT(cd_pow10(P("-2")), 20, "0.01");
    FMT(cd_pow10(P("0.5")), 24, "3.162277660168379");
    FMT(cd_exp(P("0")), 20, "1");
    FMT(cd_exp(P("1")), 24, "2.718281828459045");
    FMT(cd_ln(cd_e()), 20, "1");
    FMT(cd_ln(P("1")), 20, "0");
    FMT(cd_ln(P("0")), 20, "Not a number");
    FMT(cd_ln(P("-1")), 20, "Not a number");
    FMT(cd_log10(P("1000")), 20, "3");
    FMT(cd_log10(P("0.01")), 20, "-2");
    FMT(cd_log2(P("8")), 20, "3");
    FMT(cd_log2(P("0.125")), 20, "-3");
    CHECK(!cd_log2(P("1024")).inexact, "log2 1024 exact");
    FMT(cd_logb(P("81"), P("3")), 20, "4");
    FMT(cd_logb(P("10"), P("1")), 20, "Not a number");
    FMT(cd_fact(P("0")), 20, "1");
    FMT(cd_fact(P("1")), 20, "1");
    FMT(cd_fact(P("5")), 20, "120");
    FMT(cd_fact(P("20")), 30, "2.43290200817664e18");
    FMT(cd_fact(P("15")), 30, "1,307,674,368,000");
    FMT(cd_fact(P("0.5")), 24, "0.886226925452758");
    FMT(cd_fact(P("170")), 24, "7.257415615307999e306");
    FMT(cd_fact(P("-1")), 20, "Not a number");
    FMT(cd_fact(P("-2")), 20, "Not a number");
    FMT(cd_fact(P("3249")), 20, "Not a number");
    FMT(cd_sinh(P("0")), 20, "0");
    FMT(cd_cosh(P("0")), 20, "1");
    FMT(cd_tanh(P("100")), 20, "1");
    FMT(cd_tanh(P("-100")), 20, "-1");
    FMT(cd_acosh(P("1")), 20, "0");
    FMT(cd_acosh(P("0.5")), 20, "Not a number");
    FMT(cd_atanh(P("1")), 20, "Not a number");
    FMT(cd_pi(), 24, "3.141592653589793");
    FMT(cd_e(), 24, "2.718281828459045");
    cdec r = cd_rand(1234567890123456789ULL);
    CHECK(cd_cmp(&r, &(cdec){0}) >= 0 && cd_sciexp(&r) < 0, "rand in [0,1): %s", T(r));
}

// ---------------------------------------------------------------- brain (key sequences)

static calc *C;
static const char *disp(void) { static char b[128]; calc_display(C, b, sizeof b, 22); return b; }
static const char *expr(void) { static char b[400]; calc_expression(C, b, sizeof b); return b; }

// keys: tokens separated by spaces; numbers are typed digit by digit
static int tok(const char *t) {
    static const struct { const char *n; int k; } map[] = {
        {"+", CK_ADD}, {"-", CK_SUB}, {"*", CK_MUL}, {"x", CK_MUL}, {"/", CK_DIV}, {"=", CK_EQ}, {"%", CK_PCT}, {"neg", CK_NEG},
        {"ac", CK_AC}, {"c", CK_CLEAR}, {"back", CK_BACK}, {"(", CK_LP}, {")", CK_RP}, {"mc", CK_MC}, {"m+", CK_MPLUS},
        {"m-", CK_MMINUS}, {"mr", CK_MR}, {"sq", CK_SQ}, {"cube", CK_CUBE}, {"pow", CK_POW}, {"ypowx", CK_YPOWX}, {"exp", CK_EXP},
        {"10x", CK_10X}, {"2x", CK_2X}, {"inv", CK_INV}, {"sqrt", CK_SQRT}, {"cbrt", CK_CBRT}, {"yroot", CK_YROOT}, {"ln", CK_LN},
        {"log", CK_LOG10}, {"log2", CK_LOG2}, {"logy", CK_LOGY}, {"fact", CK_FACT}, {"sin", CK_SIN}, {"cos", CK_COS}, {"tan", CK_TAN},
        {"asin", CK_ASIN}, {"acos", CK_ACOS}, {"atan", CK_ATAN}, {"sinh", CK_SINH}, {"cosh", CK_COSH}, {"tanh", CK_TANH},
        {"asinh", CK_ASINH}, {"acosh", CK_ACOSH}, {"atanh", CK_ATANH}, {"pi", CK_PI}, {"e", CK_E}, {"rand", CK_RAND}, {"ee", CK_EE},
        {"rad", CK_RAD}, {"and", CK_AND}, {"or", CK_OR}, {"nor", CK_NOR}, {"xor", CK_XOR}, {"shl", CK_SHL1}, {"shr", CK_SHR1},
        {"shly", CK_SHLY}, {"shry", CK_SHRY}, {"rol", CK_ROL}, {"ror", CK_ROR}, {"2s", CK_2S}, {"1s", CK_1S}, {"bflip", CK_BYTEFLIP},
        {"wflip", CK_WORDFLIP}, {"ff", CK_FF}, {"00", CK_00}, {".", CK_DOT},
        {"enter", CK_EQ}, {"swap", CK_SWAP}, {"rdn", CK_ROLLDN}, {"rup", CK_ROLLUP}, {"drop", CK_DROP},
    };
    for (unsigned i = 0; i < sizeof map / sizeof map[0]; i++) if (!strcmp(map[i].n, t)) return map[i].k;
    return -1;
}
static void keys(const char *s) {
    char buf[512]; strncpy(buf, s, sizeof buf - 1); buf[sizeof buf - 1] = 0;
    for (char *t = strtok(buf, " "); t; t = strtok(NULL, " ")) {
        int k = tok(t);
        if (k >= 0) { calc_key(C, k); continue; }
        for (const char *p = t; *p; p++) {   // a number: digits (0-9, A-F) and '.'
            if (*p >= '0' && *p <= '9') calc_key(C, CK_0 + (*p - '0'));
            else if (*p >= 'A' && *p <= 'F') calc_key(C, CK_A + (*p - 'A'));
            else if (*p == '.') calc_key(C, CK_DOT);
            else { printf("bad token %s\n", t); exit(2); }
        }
    }
}
static void seq_is(const char *ks, const char *want, int line) {
    calc_key(C, CK_AC); calc_key(C, CK_AC);   // (a first AC may only clear the entry, as on the Mac: "C")
    keys(ks);
    const char *got = disp();
    checks++;
    if (strcmp(got, want)) { fails++; printf("FAIL line %d: [%s] shows \"%s\", want \"%s\" (expression \"%s\")\n", line, ks, got, want, expr()); }
}
#define SEQ(k, w) seq_is(k, w, __LINE__)
static void expr_is(const char *want, int line) {
    const char *got = expr();
    checks++;
    if (strcmp(got, want)) { fails++; printf("FAIL line %d: expression \"%s\", want \"%s\"\n", line, got, want); }
}
#define EXPR(w) expr_is(w, __LINE__)

static void brain(void) {
    C = calc_new();
    calc_set_format(C, ",", ".", 1);
    calc_set_mode(C, CM_BASIC);
    SEQ("0.1 + 0.2 =", "0.3");
    SEQ("2 + 3 * 4 =", "14");
    EXPR("2+3×4");
    SEQ("2 * 3 + 4 =", "10");
    SEQ("2 + 3 *", "3");                       // the pending operand stays on screen
    SEQ("2 * 3 +", "6");                       // the finished product shows
    SEQ("2 + 3 * 4 +", "14");
    SEQ("2 + 3 =", "5");
    SEQ("2 + 3 = =", "8");                     // repeated equals repeats "+ 3"
    SEQ("2 + 3 = = =", "11");
    SEQ("2 * 3 = =", "18");
    SEQ("10 - 2 = = =", "4");
    SEQ("8 / 2 = =", "2");
    SEQ("2 + 3 = 7 =", "10");                  // a new number after "=" takes the same "+ 3"
    SEQ("5 + =", "10");                        // the shown value is the missing operand
    SEQ("5 + = =", "15");
    SEQ("5 * =", "25");
    SEQ("2 + 3 * =", "11");
    SEQ("2 + * 3 =", "6");                     // the second operator replaces the first
    SEQ("100 + 10 %", "10");
    SEQ("100 + 10 % =", "110");
    SEQ("200 - 5 % =", "190");
    SEQ("50 * 10 % =", "5");
    SEQ("10 %", "0.1");
    SEQ("5 neg", "-5");
    SEQ("neg", "-0");
    SEQ("neg 5", "-5");
    SEQ("5 neg neg", "5");
    SEQ("2 + 3 = neg", "-5");
    SEQ("3 - 5 =", "-2");
    SEQ("1 / 0 =", "Not a number");
    SEQ("1 / 0 = 5", "5");                     // a digit after an error starts again
    SEQ("1 / 3 =", "0.3333333333333333");
    SEQ("1 / 3 * 3 =", "1");
    SEQ("1 / 3 * 3 - 1 =", "0");
    SEQ("2 / 3 =", "0.6666666666666667");
    SEQ("007", "7");
    SEQ("1.2.3", "1.23");
    SEQ(".5", "0.5");
    SEQ("0.", "0.");
    SEQ("1.50", "1.50");
    SEQ("1234567", "1,234,567");
    SEQ("12345678901234567890", "1,234,567,890,123,456");   // 16 digits at most
    SEQ("123 back", "12");
    SEQ("1 back", "0");
    SEQ("12 c", "0");
    SEQ("2 + 12 c 3 =", "5");                  // C clears the entry only
    SEQ("2 + 3 ac", "0");
    SEQ("9999999999999999 + 1 =", "1e16");
    SEQ("0.1 * 3 =", "0.3");
    SEQ("1.1 * 1.1 =", "1.21");
    SEQ("3 - 2.9 =", "0.1");
    SEQ("1 - 0.9 - 0.1 =", "0");
    SEQ("4.35 * 100 =", "435");
    SEQ("0.1 + 0.2 - 0.3 =", "0");
    SEQ("100 / 3 / 3 =", "11.11111111111111");
    SEQ("2 * 3 = 4 =", "12");
    SEQ("5 - =", "0");
    SEQ("1 + 2 + 3 + 4 =", "10");
    SEQ("10 - 4 - 3 =", "3");                  // left to right
    SEQ("64 / 4 / 2 =", "8");
    SEQ("2 - 3 * 4 + 5 =", "-5");
    SEQ("1 / 8 =", "0.125");
    SEQ("0.000001 * 0.000001 =", "0.000000000001");
    SEQ("0.000001 * 0.0000001 * 0.0001 =", "1e-17");
    SEQ("1 / 7000 =", "0.0001428571428571");
    SEQ("123456789 * 1000000000 =", "1.23456789e17");
    SEQ("123456789 * 1000000 =", "123,456,789,000,000");
    SEQ("1234567890 * 1234567890 =", "1.524157875019052e18");
    SEQ("3 neg * 3 neg =", "9");
    SEQ("50 + 10 % = =", "60");                // the % operand is repeated as 5
    SEQ("1.005 * 1000 =", "1,005");
    CHECK(calc_ac_shows_c(C) == 0, "after = the key shows AC");
    calc_key(C, CK_AC); keys("5");
    CHECK(calc_ac_shows_c(C) == 1, "while typing the key shows C");
    calc_key(C, CK_AC); keys("2 +");
    CHECK(calc_pending_op(C) == CK_ADD, "+ is highlighted");
    keys("3");
    CHECK(calc_pending_op(C) == 0, "no highlight while typing");

    calc_set_mode(C, CM_SCI);
    SEQ("( 2 + 3 ) * 4 =", "20");
    EXPR("(2+3)×4");
    SEQ("2 ( 3 + 4 ) =", "14");                // implicit multiplication
    SEQ("( ( 1 + 2 ) * ( 3 + 4 ) ) =", "21");
    SEQ("( 2 + 3 =", "5");                     // "=" closes open parentheses
    SEQ("2 + 3 ) =", "5");                     // a stray ")" is ignored
    SEQ("2 pow 10 =", "1,024");
    SEQ("2 pow 3 pow 2 =", "512");             // right-associative
    SEQ("2 * 3 pow 2 =", "18");
    SEQ("2 ypowx 3 =", "9");
    SEQ("27 yroot 3 =", "3");
    SEQ("8 logy 2 =", "3");
    SEQ("2 sq", "4");
    SEQ("2 cube", "8");
    SEQ("2 sqrt", "1.414213562373095");
    SEQ("27 cbrt", "3");
    SEQ("4 inv", "0.25");
    SEQ("0 inv", "Not a number");
    SEQ("5 fact", "120");
    SEQ("0.5 fact", "0.886226925452758");
    SEQ("30 sin", "0.5");
    SEQ("90 cos", "0");
    SEQ("45 tan", "1");
    SEQ("90 tan", "Not a number");
    SEQ("0.5 asin", "30");
    SEQ("rad pi sin", "0");
    calc_key(C, CK_RAD);                       // back to degrees
    CHECK(!calc_is_rad(C), "degrees again");
    SEQ("1 exp", "2.718281828459045");
    SEQ("e ln", "1");
    SEQ("1000 log", "3");
    SEQ("8 log2", "3");
    SEQ("3 10x", "1,000");
    SEQ("10 2x", "1,024");
    SEQ("pi", "3.141592653589793");
    SEQ("2 ee 3", "2e3");
    SEQ("2 ee 3 =", "2,000");
    SEQ("2 ee 3 neg =", "0.002");
    SEQ("1.5 ee 2 + 1 =", "151");
    SEQ("2 + 3 sq =", "11");
    SEQ("2 + sqrt =", "3.414213562373095");    // a function right after an operator takes the shown value
    SEQ("10 * 2 + 30 sin =", "20.5");
    SEQ("2 neg pow 2 =", "4");
    EXPR("(-2)^2");
    SEQ("2 pow 0.5 =", "1.414213562373095");
    SEQ("8 neg cbrt", "-2");
    SEQ("8 neg sqrt", "Not a number");
    SEQ("170 fact", "7.257415615307999e306");
    SEQ("171 fact * 1 =", "1.241018070217668e309");
    SEQ("1 ee 9999 * 10 =", "Not a number");
    SEQ("2 ( 3 ) =", "6");
    SEQ("( 1 + 2 ) ( 3 + 4 ) =", "21");
    SEQ("1 / ( 2 - 2 ) =", "Not a number");
    SEQ("sin", "0");                           // a function on the starting 0
    SEQ("10 log + 100 log =", "3");
    SEQ("2 sq sq sq", "256");
    EXPR("((2²)²)²");
    // memory
    calc_key(C, CK_MC);
    SEQ("5 m+ 3 m+ ac mr", "8");
    SEQ("2 m- ac mr", "6");
    CHECK(calc_has_memory(C), "memory set");
    calc_key(C, CK_MC);
    CHECK(!calc_has_memory(C), "memory cleared");
    SEQ("mr", "0");
    SEQ("2 + mr =", "2");
    // rand stays in [0, 1)
    calc_key(C, CK_AC); calc_key(C, CK_RAND);
    { cdec v = calc_value(C); cdec one = cd_int(1); CHECK(cd_cmp(&v, &one) < 0 && !v.neg, "rand %s", disp()); }

    // expressions shown and the tape
    calc_tape_clear(C);
    SEQ("2 + 3 * 4 =", "14");
    SEQ("30 sin + 1 =", "1.5");
    EXPR("sin(30)+1");
    CHECK(calc_tape_count(C) == 2, "tape count %d", calc_tape_count(C));
    { char e[200], r[64]; calc_tape_entry(C, 0, e, sizeof e, r, sizeof r); CHECK(!strcmp(e, "2+3×4") && !strcmp(r, "14"), "tape 0: %s = %s", e, r); }
    { char e[200], r[64]; calc_tape_entry(C, 1, e, sizeof e, r, sizeof r); CHECK(!strcmp(e, "sin(30)+1") && !strcmp(r, "1.5"), "tape 1: %s = %s", e, r); }
    SEQ("2 + 3 * 4 = =", "56");
    { char e[200], r[64]; calc_tape_entry(C, calc_tape_count(C) - 1, e, sizeof e, r, sizeof r); CHECK(!strcmp(e, "14×4") && !strcmp(r, "56"), "repeat on tape: %s = %s", e, r); }
    SEQ("27 yroot 3 =", "3");
    EXPR("³√27");
    SEQ("2 ypowx 3 =", "9");
    EXPR("3^2");
    SEQ("8 logy 2 =", "3");
    EXPR("log₂(8)");
    calc_key(C, CK_AC);
    calc_tape_recall(C, 0);
    CHECK(!strcmp(disp(), "14"), "tape recall %s", disp());
    keys("+ 1 =");
    CHECK(!strcmp(disp(), "15"), "after recall %s", disp());

    // copy / paste
    char cb[128];
    SEQ("1234.5", "1,234.5");
    calc_copy(C, cb, sizeof cb);
    CHECK(!strcmp(cb, "1234.5"), "copy %s", cb);
    SEQ("2 / 3 =", "0.6666666666666667");
    calc_copy(C, cb, sizeof cb);
    CHECK(!strcmp(cb, "0.6666666666666667"), "copy %s", cb);
    calc_key(C, CK_AC);
    CHECK(calc_paste(C, "1,234,567.25"), "paste grouped");
    CHECK(!strcmp(disp(), "1,234,567.25"), "pasted %s", disp());
    CHECK(calc_paste(C, " -3.5e2 "), "paste exp");
    CHECK(!strcmp(disp(), "-350"), "pasted %s", disp());
    CHECK(calc_paste(C, "\xE2\x88\x92" "7"), "paste unicode minus");
    CHECK(!strcmp(disp(), "-7"), "pasted %s", disp());
    CHECK(!calc_paste(C, "hello"), "paste text refused");
    calc_key(C, CK_AC); keys("2 +");
    calc_paste(C, "3"); keys("=");
    CHECK(!strcmp(disp(), "5"), "paste as operand %s", disp());

    // a Spanish iPad: "." groups, "," is the decimal separator
    calc_set_format(C, ".", ",", 1);
    calc_key(C, CK_AC); calc_key(C, CK_AC);
    CHECK(calc_paste(C, "1.234.567,89"), "paste es");
    CHECK(!strcmp(disp(), "1.234.567,89"), "pasted es %s", disp());
    keys("* 2 =");
    CHECK(!strcmp(disp(), "2.469.135,78"), "es result %s", disp());
    calc_copy(C, cb, sizeof cb);
    CHECK(!strcmp(cb, "2469135,78"), "es copy %s", cb);
    SEQ("1.5", "1,5");
    calc_set_format(C, ",", ".", 1);
    // Programmer
    calc_set_mode(C, CM_PROG);
    calc_set_base(C, 16);
    SEQ("FF", "FF");
    calc_set_base(C, 10);
    CHECK(!strcmp(disp(), "255"), "FF in decimal %s", disp());
    calc_set_base(C, 2);
    CHECK(!strcmp(disp(), "1111 1111"), "FF in binary %s", disp());
    calc_set_base(C, 8);
    CHECK(!strcmp(disp(), "377"), "FF in octal %s", disp());
    calc_set_base(C, 16);
    SEQ("F0 and 3C =", "30");
    SEQ("F0 or 0F =", "FF");
    SEQ("FF xor 0F =", "F0");
    SEQ("0 nor 0 =", "FFFFFFFFFFFFFFFF");
    SEQ("1 shl", "2");
    SEQ("8 shr", "4");
    SEQ("1 shly 3F =", "8000000000000000");
    SEQ("1 shly 40 =", "0");
    SEQ("8000000000000000 shry 3F =", "1");
    SEQ("1 ror", "8000000000000000");
    SEQ("8000000000000000 rol", "1");
    SEQ("1 2s", "FFFFFFFFFFFFFFFF");
    SEQ("0 1s", "FFFFFFFFFFFFFFFF");
    SEQ("1234 bflip", "3412");
    SEQ("123456 bflip", "56341200");
    SEQ("1234 wflip", "12340000");
    SEQ("A ff", "AFF");
    SEQ("1 00", "100");
    SEQ("FFFFFFFFFFFFFFFF 1", "FFFFFFFFFFFFFFFF");   // 64 bits is the limit
    SEQ("FFFFFFFFFFFFFFFF + 1 =", "0");              // wraps like the hardware
    SEQ("0 - 1 =", "FFFFFFFFFFFFFFFF");
    calc_set_base(C, 10);
    SEQ("7 / 2 =", "3");
    SEQ("0 - 1 =", "18446744073709551615");
    SEQ("5 / 0 =", "Not a number");
    SEQ("2 + 3 * 4 =", "14");
    SEQ("1 + 2 and 3 =", "3");                       // AND binds weaker than +
    SEQ("6 = =", "6");
    SEQ("10 + 5 = =", "20");
    SEQ("9", "9");
    calc_key(C, CK_AC); keys("5"); calc_toggle_bit(C, 1);
    CHECK(!strcmp(disp(), "7"), "bit toggle %s", disp());
    calc_toggle_bit(C, 63);
    CHECK(!strcmp(disp(), "9223372036854775815"), "bit 63 %s", disp());
    calc_key(C, CK_AC); keys("A");
    CHECK(!strcmp(disp(), "0"), "A ignored in decimal %s", disp());
    calc_set_base(C, 8); calc_key(C, CK_AC); keys("8 9 7");
    CHECK(!strcmp(disp(), "7"), "8 and 9 ignored in octal %s", disp());
    calc_set_base(C, 16);
    CHECK(calc_paste(C, "0x1f"), "paste hex");
    CHECK(!strcmp(disp(), "1F"), "pasted %s", disp());
    calc_set_base(C, 10);
    // mode switches carry the value
    calc_key(C, CK_AC); keys("42");
    calc_set_mode(C, CM_BASIC);
    CHECK(!strcmp(disp(), "42"), "prog -> basic %s", disp());
    keys("/ 4 =");
    calc_set_mode(C, CM_PROG);
    CHECK(!strcmp(disp(), "10"), "10.5 -> prog truncates %s", disp());
    calc_set_mode(C, CM_BASIC);
    keys("ac 3 neg");
    calc_set_mode(C, CM_PROG);
    calc_set_base(C, 16);
    CHECK(!strcmp(disp(), "FFFFFFFFFFFFFFFD"), "-3 -> prog %s", disp());
    calc_set_mode(C, CM_SCI);
    CHECK(!strcmp(disp(), "1.844674407370955e19"), "prog -> sci %s", disp());

    // state round trip
    calc_set_mode(C, CM_SCI);
    calc_key(C, CK_AC); keys("2 / 7 = m+");
    char st[4096];
    calc_save(C, st, sizeof st);
    calc *D = calc_new();
    calc_set_format(D, ",", ".", 1);
    CHECK(calc_restore(D, st), "restore");
    char a[128], b[128];
    calc_display(C, a, sizeof a, 22); calc_display(D, b, sizeof b, 22);
    CHECK(!strcmp(a, b), "restored display %s vs %s", a, b);
    CHECK(calc_has_memory(D) && calc_tape_count(D) == calc_tape_count(C) && calc_mode(D) == CM_SCI, "restored memory, tape, mode");
    calc_free(D);
    calc_free(C);
}

#include <time.h>
static void bench(void) {
    struct { const char *n; cdec (*f)(cdec); } fs[] = { {"sqrt", cd_sqrt}, {"exp", cd_exp}, {"ln", cd_ln}, {"sinh", cd_sinh}, {"asinh", cd_asinh}, {"fact", cd_fact} };
    cdec x = P("0.7"), y = P("12.345");
    for (unsigned i = 0; i < sizeof fs / sizeof fs[0]; i++) {
        clock_t t0 = clock();
        for (int k = 0; k < 200; k++) { volatile cdec r = fs[i].f(k & 1 ? x : y); (void)r; }
        printf("bench %-6s %.3f ms per call\n", fs[i].n, (clock() - t0) * 1000.0 / CLOCKS_PER_SEC / 200);
    }
    clock_t t0 = clock();
    for (int k = 0; k < 200; k++) { volatile cdec r = cd_sin(k & 1 ? x : y, 0); r = cd_atan(y, 1); r = cd_pow(y, x); r = cd_div(x, y); (void)r; }
    printf("bench sin+atan+pow+div %.3f ms per round\n", (clock() - t0) * 1000.0 / CLOCKS_PER_SEC / 200);
}

// 1.8.9.9 (F43): RPN, as macOS Calculator's View > RPN Mode (Basic and Scientific). A reference list of key sequences and their X.
static void rpn(void) {
    C = calc_new();
    calc_set_format(C, ",", ".", 1);
    calc_set_mode(C, CM_SCI);
    calc_set_rpn(C, 1);
    checks++; if (!calc_rpn(C)) { fails++; printf("FAIL rpn: not on in Scientific\n"); }
    SEQ("3 enter 4 +", "7");
    SEQ("3 enter 4 * 2 +", "14");                // the result lifts the stack for the next number: 12 + 2
    SEQ("2 enter 3 enter 4 + *", "14");          // 2 x (3 + 4)
    SEQ("5 enter 2 swap -", "-3");               // Y and X exchanged: 2 - 5
    SEQ("10 enter 4 -", "6");
    SEQ("10 enter 4 /", "2.5");
    SEQ("3 enter enter *", "9");                 // Enter twice: X x X
    SEQ("1 enter 2 enter 3 drop", "2");          // X dropped, Y comes down
    SEQ("1 enter 2 enter 3 rdn", "2");           // roll down: X to the bottom, Y into X
    SEQ("1 enter 2 enter 3 rdn rdn", "1");
    SEQ("1 enter 2 enter 3 rup", "1");           // roll up: the bottom into X
    SEQ("200 enter 15 %", "30");                 // X percent of Y, Y stays
    SEQ("200 enter 15 % +", "230");
    SEQ("5 +", "5");                             // an empty stack gives Y = 0
    SEQ("9 sqrt", "3");
    SEQ("9 sqrt 1 +", "4");                      // a function's result lifts too
    SEQ("2 enter 10 pow", "1,024");              // Y to the power X
    SEQ("0.1 enter 0.2 +", "0.3");               // the decimal engine as everywhere
    SEQ("2 enter pi *", "6.283185307179586");
    SEQ("7 enter 0 /", "Not a number");
    calc_key(C, CK_AC); calc_key(C, CK_AC); keys("1 enter 2 enter 3");
    checks++; if (calc_stack_count(C) != 2) { fails++; printf("FAIL rpn: stack count %d, want 2\n", calc_stack_count(C)); }
    { char y[64]; calc_stack_entry(C, 0, y, sizeof y, 20); checks++; if (strcmp(y, "2")) { fails++; printf("FAIL rpn: Y \"%s\", want 2\n", y); } }
    EXPR("1   2");                                // the expression line shows the stack, Y last
    keys("ac");                                   // (C: the typed 3 first)
    keys("ac");
    checks++; if (calc_stack_count(C) != 0 || strcmp(disp(), "0")) { fails++; printf("FAIL rpn: AC leaves %d on the stack, shows %s\n", calc_stack_count(C), disp()); }
    keys("3 enter 4 +");
    { int n = calc_tape_count(C); char e[200], r[64]; calc_tape_entry(C, n - 1, e, sizeof e, r, sizeof r);
      checks++; if (strcmp(e, "3+4") || strcmp(r, "7")) { fails++; printf("FAIL rpn: tape \"%s\" = \"%s\", want 3+4 = 7\n", e, r); } }
    checks++; if (!calc_key_enabled(C, CK_LP) || !calc_key_enabled(C, CK_RP) || !calc_key_enabled(C, CK_SWAP)) { fails++; printf("FAIL rpn: keys enabled wrong\n"); }
    SEQ("5 enter 2 ( -", "-3");                   // "(" is x<->y in RPN
    SEQ("1 enter 2 enter 3 )", "2");              // ")" rolls down
    SEQ("1 enter 2 enter 3 enter back", "3");     // Delete with nothing typed drops X (the 3 Enter pushed)
    SEQ("1 enter 23 back", "2");                  // while typing it still deletes a digit
    char sv[4096]; calc_save(C, sv, sizeof sv);
    calc *R = calc_new(); calc_restore(R, sv);
    checks++; if (!calc_rpn(R)) { fails++; printf("FAIL rpn: not kept across save / restore\n"); }
    calc_free(R);
    calc_set_mode(C, CM_BASIC);
    SEQ("6 enter 7 *", "42");                     // Basic has RPN too
    calc_set_mode(C, CM_PROG);
    checks++; if (calc_rpn(C) || calc_key_enabled(C, CK_SWAP)) { fails++; printf("FAIL rpn: still on in Programmer\n"); }
    calc_set_rpn(C, 1);
    checks++; if (calc_rpn(C)) { fails++; printf("FAIL rpn: turned on in Programmer\n"); }
    calc_set_mode(C, CM_BASIC);
    calc_set_rpn(C, 1); keys("12 enter 3"); calc_set_rpn(C, 0);
    checks++; if (calc_rpn(C) || strcmp(disp(), "3")) { fails++; printf("FAIL rpn: off keeps the shown value (got %s)\n", disp()); }
    SEQ("2 + 3 =", "5");                          // and the usual keys again
    calc_free(C);
}

int main(int argc, char **argv) {
    if (argc > 1 && !strcmp(argv[1], "bench")) { bench(); return 0; }
    rpn();
    arithmetic();
    formatting();
    functions();
    brain();
    printf("%d checks, %d failed\n", checks, fails);
    return fails ? 1 : 0;
}
